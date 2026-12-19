import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// File bukan format .lfmr yang valid, versinya tidak didukung, atau rusak.
class LfmrFormatException implements Exception {
  final String message;
  const LfmrFormatException(this.message);

  @override
  String toString() => message;
}

/// Password atau kode pemulihan yang dimasukkan tidak cocok.
class LfmrWrongSecretException implements Exception {
  const LfmrWrongSecretException();

  @override
  String toString() => 'Password atau kode pemulihan salah.';
}

/// Info singkat sebuah file .lfmr tanpa membukanya.
class LfmrInfo {
  final bool encrypted;
  final int version;

  const LfmrInfo({required this.encrypted, required this.version});
}

/// Codec file backup `.lfmr`.
///
/// Struktur file:
/// - 6 byte awal: `LFMR` + versi format (1 byte) + mode (1 byte;
///   0 = tanpa password, 1 = terenkripsi).
/// - Mode 0: sisanya adalah data JSON yang dikompres gzip.
/// - Mode 1: 4 byte panjang header (big-endian), header JSON, lalu data
///   (gzip lalu AES-256-GCM, dengan tag di ujung).
///
/// Enkripsi mengikuti pola "dual-lock" (lihat docs/decisions.md): sebuah
/// kunci data acak 256-bit mengenkripsi isi backup (AES-256-GCM). Kunci
/// data itu lalu dikunci dua kali secara independen, sekali oleh kunci
/// turunan password dan sekali oleh kunci turunan kode pemulihan
/// (PBKDF2-HMAC-SHA256, 210.000 iterasi). Semuanya offline: tanpa password
/// DAN tanpa kode pemulihan, data tidak bisa dipulihkan oleh siapa pun.
/// Header ikut diautentikasi sebagai AAD, jadi perubahan pada header
/// (atau data) terdeteksi.
class LfmrCodec {
  const LfmrCodec._();

  static const int formatVersion = 1;
  static const int defaultIterations = 210000;

  static const List<int> _magic = [0x4C, 0x46, 0x4D, 0x52]; // "LFMR"
  static const int _prefixLength = 6;
  static const int _maxHeaderLength = 64 * 1024;
  static const int _maxIterations = 10 * 1000 * 1000;

  /// Alfabet Crockford base32 (tanpa I, L, O, U supaya tidak ambigu).
  static const String _recoveryAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const int recoveryCodeLength = 25; // 25 x 5 bit = 125 bit

  static final Random _random = Random.secure();

  // ---------------------------------------------------------------- Kode

  /// Membuat kode pemulihan acak, mis. `7K2M9-X4QPD-...` (5 kelompok x 5).
  static String generateRecoveryCode() {
    final chars = List.generate(
      recoveryCodeLength,
      (_) => _recoveryAlphabet[_random.nextInt(_recoveryAlphabet.length)],
    );
    final groups = <String>[];
    for (var i = 0; i < chars.length; i += 5) {
      groups.add(chars.sublist(i, i + 5).join());
    }
    return groups.join('-');
  }

  /// Merapikan kode yang diketik user: huruf besar, buang pemisah, dan
  /// ganti karakter yang mudah tertukar (O -> 0, I/L -> 1).
  static String normalizeRecoveryCode(String input) {
    final upper = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return upper
        .replaceAll('O', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1');
  }

  static bool isValidRecoveryCode(String input) {
    final normalized = normalizeRecoveryCode(input);
    return normalized.length == recoveryCodeLength &&
        normalized.split('').every(_recoveryAlphabet.contains);
  }

  // ------------------------------------------------------------- Inspect

  /// Memeriksa awal file. Melempar [LfmrFormatException] jika bukan .lfmr.
  static LfmrInfo inspect(Uint8List bytes) {
    if (bytes.length < _prefixLength) {
      throw const LfmrFormatException('File bukan backup LifeMora (.lfmr).');
    }
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) {
        throw const LfmrFormatException('File bukan backup LifeMora (.lfmr).');
      }
    }
    final version = bytes[4];
    if (version == 0 || version > formatVersion) {
      throw const LfmrFormatException(
        'Versi file backup ini lebih baru dari aplikasi. Perbarui LifeMora '
        'dulu.',
      );
    }
    final mode = bytes[5];
    if (mode != 0 && mode != 1) {
      throw const LfmrFormatException('File backup tidak dikenali.');
    }
    return LfmrInfo(encrypted: mode == 1, version: version);
  }

  // -------------------------------------------------------------- Encode

  /// Membungkus [payload] (JSON UTF-8) menjadi file .lfmr.
  ///
  /// Jika [password] dan [recoveryCode] diberikan, hasilnya terenkripsi.
  /// Jika keduanya null, hasilnya hanya dikompres (tanpa password).
  static Future<Uint8List> encode(
    Uint8List payload, {
    String? password,
    String? recoveryCode,
    int iterations = defaultIterations,
  }) async {
    final compressed = Uint8List.fromList(gzip.encode(payload));

    if (password == null && recoveryCode == null) {
      final out = BytesBuilder(copy: false)
        ..add(_prefix(encrypted: false))
        ..add(compressed);
      return out.toBytes();
    }
    if (password == null || recoveryCode == null) {
      throw ArgumentError(
        'Backup terenkripsi butuh password DAN kode pemulihan.',
      );
    }
    if (iterations < 1 || iterations > _maxIterations) {
      throw ArgumentError('Jumlah iterasi tidak valid.');
    }

    final dataKey = _randomBytes(32);
    final pwSalt = _randomBytes(16);
    final rcSalt = _randomBytes(16);
    final pwNonce = _randomBytes(12);
    final rcNonce = _randomBytes(12);
    final dataNonce = _randomBytes(12);

    final pwSecret = Uint8List.fromList(utf8.encode(password));
    final rcSecret = Uint8List.fromList(
      utf8.encode(normalizeRecoveryCode(recoveryCode)),
    );

    // Dua derivasi kunci berat dijalankan paralel di isolate terpisah
    // supaya UI tidak macet.
    final keys = await Future.wait([
      Isolate.run(() => _deriveKey(pwSecret, pwSalt, iterations)),
      Isolate.run(() => _deriveKey(rcSecret, rcSalt, iterations)),
    ]);

    final pwWrapped = await _seal(keys[0], pwNonce, dataKey, _wrapAad('pw'));
    final rcWrapped = await _seal(keys[1], rcNonce, dataKey, _wrapAad('rc'));

    final header = <String, Object?>{
      'cipher': 'AES-256-GCM',
      'kdf': {'alg': 'PBKDF2-HMAC-SHA256', 'iter': iterations},
      'pw': {
        'salt': base64Encode(pwSalt),
        'nonce': base64Encode(pwNonce),
        'wrapped': base64Encode(pwWrapped),
      },
      'rc': {
        'salt': base64Encode(rcSalt),
        'nonce': base64Encode(rcNonce),
        'wrapped': base64Encode(rcWrapped),
      },
      'data': {'nonce': base64Encode(dataNonce)},
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(header)));

    final prefix = _prefix(encrypted: true);
    final aad = _dataAad(prefix, headerBytes);
    final ciphertext = await _seal(dataKey, dataNonce, compressed, aad);

    final lengthBytes = ByteData(4)..setUint32(0, headerBytes.length);
    final out = BytesBuilder(copy: false)
      ..add(prefix)
      ..add(lengthBytes.buffer.asUint8List())
      ..add(headerBytes)
      ..add(ciphertext);
    return out.toBytes();
  }

  // -------------------------------------------------------------- Decode

  /// Membuka file .lfmr dan mengembalikan payload JSON (UTF-8).
  ///
  /// Untuk file terenkripsi, isi salah satu: [password] atau [recoveryCode].
  /// Melempar [LfmrWrongSecretException] jika salah dan
  /// [LfmrFormatException] jika file rusak.
  static Future<Uint8List> decode(
    Uint8List bytes, {
    String? password,
    String? recoveryCode,
  }) async {
    final info = inspect(bytes);

    if (!info.encrypted) {
      return _gunzip(Uint8List.sublistView(bytes, _prefixLength));
    }

    if ((password == null) == (recoveryCode == null)) {
      throw ArgumentError('Isi salah satu: password atau kode pemulihan.');
    }

    if (bytes.length < _prefixLength + 4) {
      throw const LfmrFormatException('File backup rusak.');
    }
    final headerLength =
        ByteData.sublistView(bytes, _prefixLength, _prefixLength + 4)
            .getUint32(0);
    final headerStart = _prefixLength + 4;
    final headerEnd = headerStart + headerLength;
    if (headerLength == 0 ||
        headerLength > _maxHeaderLength ||
        headerEnd > bytes.length) {
      throw const LfmrFormatException('File backup rusak.');
    }
    final headerBytes =
        Uint8List.sublistView(bytes, headerStart, headerEnd);
    final ciphertext = Uint8List.sublistView(bytes, headerEnd);

    final Map<String, dynamic> header;
    final int iterations;
    final Map<String, dynamic> section;
    final Uint8List dataNonce;
    try {
      header = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;
      iterations = (header['kdf'] as Map<String, dynamic>)['iter'] as int;
      section = header[password != null ? 'pw' : 'rc'] as Map<String, dynamic>;
      dataNonce = Uint8List.fromList(
        base64Decode((header['data'] as Map<String, dynamic>)['nonce']
            as String),
      );
    } catch (_) {
      throw const LfmrFormatException('File backup rusak.');
    }
    if (iterations < 1 || iterations > _maxIterations) {
      throw const LfmrFormatException('File backup rusak.');
    }

    final Uint8List salt;
    final Uint8List nonce;
    final Uint8List wrapped;
    try {
      salt = Uint8List.fromList(base64Decode(section['salt'] as String));
      nonce = Uint8List.fromList(base64Decode(section['nonce'] as String));
      wrapped = Uint8List.fromList(base64Decode(section['wrapped'] as String));
    } catch (_) {
      throw const LfmrFormatException('File backup rusak.');
    }

    final secret = Uint8List.fromList(
      utf8.encode(
        password ?? normalizeRecoveryCode(recoveryCode!),
      ),
    );
    final kek = await Isolate.run(() => _deriveKey(secret, salt, iterations));

    final Uint8List dataKey;
    try {
      dataKey = await _open(
        kek,
        nonce,
        wrapped,
        _wrapAad(password != null ? 'pw' : 'rc'),
      );
    } catch (_) {
      // Tag GCM tidak cocok: secret yang dimasukkan salah.
      throw const LfmrWrongSecretException();
    }

    final Uint8List compressed;
    try {
      compressed = await _open(
        dataKey,
        dataNonce,
        ciphertext,
        _dataAad(Uint8List.sublistView(bytes, 0, _prefixLength), headerBytes),
      );
    } catch (_) {
      throw const LfmrFormatException(
        'File backup rusak atau sudah diubah.',
      );
    }
    return _gunzip(compressed);
  }

  // ------------------------------------------------------------- Internal

  static Uint8List _prefix({required bool encrypted}) =>
      Uint8List.fromList([..._magic, formatVersion, encrypted ? 1 : 0]);

  static Uint8List _randomBytes(int length) => Uint8List.fromList(
        List<int>.generate(length, (_) => _random.nextInt(256)),
      );

  static Uint8List _wrapAad(String slot) =>
      Uint8List.fromList(utf8.encode('LFMR-wrap-v1|$slot'));

  static Uint8List _dataAad(Uint8List prefix, Uint8List headerBytes) {
    final out = BytesBuilder(copy: false)
      ..add(utf8.encode('LFMR-data-v1|'))
      ..add(prefix)
      ..add(headerBytes);
    return out.toBytes();
  }

  static Uint8List _gunzip(Uint8List bytes) {
    try {
      return Uint8List.fromList(gzip.decode(bytes));
    } catch (_) {
      throw const LfmrFormatException('Isi backup rusak.');
    }
  }

  /// AES-256-GCM: hasil = ciphertext + tag 16 byte.
  static Future<Uint8List> _seal(
    Uint8List key,
    Uint8List nonce,
    Uint8List plain,
    Uint8List aad,
  ) async {
    final box = await AesGcm.with256bits().encrypt(
      plain,
      secretKey: SecretKey(key),
      nonce: nonce,
      aad: aad,
    );
    return Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
  }

  static Future<Uint8List> _open(
    Uint8List key,
    Uint8List nonce,
    Uint8List sealed,
    Uint8List aad,
  ) async {
    const macLength = 16;
    if (sealed.length < macLength) {
      throw const LfmrFormatException('File backup rusak.');
    }
    final box = SecretBox(
      sealed.sublist(0, sealed.length - macLength),
      nonce: nonce,
      mac: Mac(sealed.sublist(sealed.length - macLength)),
    );
    final plain = await AesGcm.with256bits().decrypt(
      box,
      secretKey: SecretKey(key),
      aad: aad,
    );
    return Uint8List.fromList(plain);
  }
}

/// Derivasi kunci PBKDF2-HMAC-SHA256 (berjalan di isolate).
Future<Uint8List> _deriveKey(
  Uint8List secret,
  Uint8List salt,
  int iterations,
) async {
  final pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  );
  final key = await pbkdf2.deriveKey(
    secretKey: SecretKey(secret),
    nonce: salt,
  );
  return Uint8List.fromList(await key.extractBytes());
}
