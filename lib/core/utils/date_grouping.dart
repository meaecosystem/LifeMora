import 'package:intl/intl.dart';

/// Mengelompokkan sebuah daftar item (yang punya tanggal) menjadi label
/// hari yang enak dibaca manusia: "Hari ini", "Kemarin", atau tanggal
/// penuh (mis. "12 Desember 2026") untuk hari-hari sebelumnya.
///
/// Dipakai untuk riwayat log aktivitas, supaya tampilannya terasa rapi
/// (lihat README: "aku juga mau rapih dan enak visual nya bukan sembarangan
/// log biasa") alih-alih sekadar daftar datar tanpa konteks waktu.
class DateGrouping {
  const DateGrouping._();

  static final DateFormat _fullDateFormat = DateFormat('d MMMM yyyy', 'id_ID');

  static String labelFor(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final difference = today.difference(target).inDays;

    if (difference == 0) return 'Hari ini';
    if (difference == 1) return 'Kemarin';
    return _fullDateFormat.format(date);
  }

  /// Mengelompokkan [items] berdasarkan label hari dari [dateOf], sambil
  /// mempertahankan urutan asli di dalam tiap grup (pemanggil diharapkan
  /// sudah mengurutkan [items] dari terbaru ke terlama sebelumnya).
  static Map<String, List<T>> groupByDay<T>(
    List<T> items,
    DateTime Function(T item) dateOf,
  ) {
    final result = <String, List<T>>{};
    for (final item in items) {
      final label = labelFor(dateOf(item));
      result.putIfAbsent(label, () => []).add(item);
    }
    return result;
  }
}
