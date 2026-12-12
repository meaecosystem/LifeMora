/// Konstanta yang dipakai lintas fitur di LifeMora.
class AppConstants {
  AppConstants._();

  static const String appName = 'LifeMora';

  /// Nama file database SQLite lokal.
  static const String databaseFileName = 'lifemora.db';

  /// Nama field "appName" yang ditulis ke file backup, dipakai saat impor
  /// untuk validasi bahwa file yang dipilih memang backup LifeMora.
  static const String backupAppIdentifier = 'LifeMora';

  /// Versi format file backup saat ini. Naikkan setiap kali struktur JSON
  /// backup berubah secara tidak kompatibel, supaya proses impor bisa
  /// menangani file backup versi lama dengan benar.
  static const int backupFormatVersion = 1;
}
