/// Menghasilkan judul default untuk activity log yang dibiarkan kosong
/// oleh pengguna, berpola "Aktivitas N".
///
/// Aturan (lihat docs/decisions.md & docs/data-model.md bagian "Aturan
/// UI/UX Log Aktivitas"): N adalah angka terkecil yang BELUM dipakai di
/// antara log-log tanpa judul yang MASIH ADA saat ini -- bukan counter
/// permanen yang terus naik, dan bukan reset harian. Contoh: jika "Aktivitas
/// 1" dan "Aktivitas 2" ada lalu keduanya dihapus, log berikutnya kembali
/// mendapat nama "Aktivitas 1".
class DefaultTitleGenerator {
  const DefaultTitleGenerator._();

  static const String _prefix = 'Aktivitas';
  static final RegExp _pattern = RegExp(r'^Aktivitas (\d+)$');

  /// [existingDefaultTitles] adalah daftar judul activity log yang masih
  /// ada di database SAAT INI dan sudah berpola "Aktivitas N" (judul lain
  /// di luar pola ini diabaikan, karena berarti pengguna sudah mengetik
  /// judulnya sendiri -- bukan default).
  static String next(List<String> existingDefaultTitles) {
    final usedNumbers = <int>{};
    for (final title in existingDefaultTitles) {
      final match = _pattern.firstMatch(title);
      if (match != null) {
        usedNumbers.add(int.parse(match.group(1)!));
      }
    }

    var candidate = 1;
    while (usedNumbers.contains(candidate)) {
      candidate++;
    }

    return '$_prefix $candidate';
  }
}
