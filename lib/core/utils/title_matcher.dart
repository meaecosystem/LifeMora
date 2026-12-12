/// Util pencocokan judul untuk fitur "kaitkan log aktivitas ke roadmap".
///
/// Lihat docs/decisions.md bagian "Log Aktivitas" untuk alasan di balik
/// aturan pencocokan ini:
/// - Case-insensitive ("Belajar" == "belajar")
/// - Trim spasi berlebih di awal/akhir ("  belajar " == "belajar")
/// - TIDAK ada toleransi typo/fuzzy ("Belajar" != "Beajar")
///
/// Pencocokan sengaja dibuat ketat (bukan fuzzy matching penuh, mis. bukan
/// Levenshtein distance) supaya pengaitan data antara log aktivitas dan
/// node roadmap tetap bisa diprediksi dan tidak keliru mengaitkan dua hal
/// yang sebenarnya berbeda hanya karena terdengar/terlihat mirip.
class TitleMatcher {
  const TitleMatcher._();

  /// Menormalkan judul untuk keperluan perbandingan: lowercase + trim
  /// spasi di awal/akhir + rapikan spasi ganda di tengah menjadi satu.
  static String normalize(String title) {
    return title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Mengembalikan true jika dua judul dianggap "sama" menurut aturan
  /// pencocokan LifeMora (lihat dokumentasi kelas ini).
  static bool isMatch(String a, String b) {
    return normalize(a) == normalize(b);
  }

  /// Mencari node roadmap pertama dari [candidates] yang judulnya cocok
  /// dengan [title]. Mengembalikan null jika tidak ada yang cocok.
  ///
  /// [candidates] adalah map dari id node -> judul node, supaya fungsi ini
  /// tidak perlu bergantung pada tipe model/tabel Drift tertentu dan mudah
  /// diuji secara terisolasi.
  static MapEntry<int, String>? findMatch(
    String title,
    Map<int, String> candidates,
  ) {
    final normalizedTitle = normalize(title);
    for (final entry in candidates.entries) {
      if (normalize(entry.value) == normalizedTitle) {
        return entry;
      }
    }
    return null;
  }
}
