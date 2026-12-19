import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lifemora/core/backup/lfmr_codec.dart';

// Iterasi rendah supaya tes cepat; produksi memakai 210.000.
const _fastIterations = 1000;

Uint8List _payload([String text = '{"hello":"dunia"}']) =>
    Uint8List.fromList(utf8.encode(text));

void main() {
  group('LfmrCodec tanpa password', () {
    test('round-trip dan terdeteksi tidak terenkripsi', () async {
      final file = await LfmrCodec.encode(_payload());
      final info = LfmrCodec.inspect(file);
      expect(info.encrypted, isFalse);
      expect(utf8.decode(await LfmrCodec.decode(file)), '{"hello":"dunia"}');
    });
  });

  group('LfmrCodec terenkripsi', () {
    test('dibuka dengan password', () async {
      final code = LfmrCodec.generateRecoveryCode();
      final file = await LfmrCodec.encode(
        _payload(),
        password: 'rahasia-123',
        recoveryCode: code,
        iterations: _fastIterations,
      );
      expect(LfmrCodec.inspect(file).encrypted, isTrue);
      final out = await LfmrCodec.decode(file, password: 'rahasia-123');
      expect(utf8.decode(out), '{"hello":"dunia"}');
    });

    test('dibuka dengan kode pemulihan (huruf kecil & tanpa strip)', () async {
      final code = LfmrCodec.generateRecoveryCode();
      final file = await LfmrCodec.encode(
        _payload(),
        password: 'rahasia-123',
        recoveryCode: code,
        iterations: _fastIterations,
      );
      final typed = code.toLowerCase().replaceAll('-', ' ');
      final out = await LfmrCodec.decode(file, recoveryCode: typed);
      expect(utf8.decode(out), '{"hello":"dunia"}');
    });

    test('password salah melempar LfmrWrongSecretException', () async {
      final file = await LfmrCodec.encode(
        _payload(),
        password: 'benar-benar',
        recoveryCode: LfmrCodec.generateRecoveryCode(),
        iterations: _fastIterations,
      );
      expect(
        () => LfmrCodec.decode(file, password: 'salah-salah'),
        throwsA(isA<LfmrWrongSecretException>()),
      );
    });

    test('kode pemulihan salah melempar LfmrWrongSecretException', () async {
      final file = await LfmrCodec.encode(
        _payload(),
        password: 'benar-benar',
        recoveryCode: LfmrCodec.generateRecoveryCode(),
        iterations: _fastIterations,
      );
      expect(
        () => LfmrCodec.decode(
          file,
          recoveryCode: LfmrCodec.generateRecoveryCode(),
        ),
        throwsA(isA<LfmrWrongSecretException>()),
      );
    });

    test('data yang diubah terdeteksi (bukan dibaca diam-diam)', () async {
      final file = await LfmrCodec.encode(
        _payload(),
        password: 'rahasia-123',
        recoveryCode: LfmrCodec.generateRecoveryCode(),
        iterations: _fastIterations,
      );
      final tampered = Uint8List.fromList(file);
      tampered[tampered.length - 1] ^= 0x01; // balik satu bit di tag
      expect(
        () => LfmrCodec.decode(tampered, password: 'rahasia-123'),
        throwsA(isA<LfmrFormatException>()),
      );
    });

    test('dua backup dari data sama menghasilkan byte berbeda', () async {
      final a = await LfmrCodec.encode(
        _payload(),
        password: 'rahasia-123',
        recoveryCode: LfmrCodec.generateRecoveryCode(),
        iterations: _fastIterations,
      );
      final b = await LfmrCodec.encode(
        _payload(),
        password: 'rahasia-123',
        recoveryCode: LfmrCodec.generateRecoveryCode(),
        iterations: _fastIterations,
      );
      expect(a, isNot(equals(b)));
    });
  });

  group('LfmrCodec.inspect', () {
    test('menolak file yang bukan .lfmr', () {
      expect(
        () => LfmrCodec.inspect(Uint8List.fromList(utf8.encode('bukan lfmr'))),
        throwsA(isA<LfmrFormatException>()),
      );
    });

    test('menolak versi format yang lebih baru', () {
      final bytes = Uint8List.fromList([0x4C, 0x46, 0x4D, 0x52, 99, 0]);
      expect(
        () => LfmrCodec.inspect(bytes),
        throwsA(isA<LfmrFormatException>()),
      );
    });
  });

  group('Kode pemulihan', () {
    test('format 5 kelompok x 5 dan valid', () {
      final code = LfmrCodec.generateRecoveryCode();
      expect(RegExp(r'^([0-9A-Z]{5}-){4}[0-9A-Z]{5}$').hasMatch(code), isTrue);
      expect(LfmrCodec.isValidRecoveryCode(code), isTrue);
    });

    test('karakter mirip dinormalkan (O->0, I/L->1)', () {
      expect(LfmrCodec.normalizeRecoveryCode('o-i-l'), '011');
    });

    test('panjang salah tidak valid', () {
      expect(LfmrCodec.isValidRecoveryCode('ABC'), isFalse);
    });
  });
}
