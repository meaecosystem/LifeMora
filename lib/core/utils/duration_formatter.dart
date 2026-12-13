/// Util pemformatan durasi untuk tampilan timer & riwayat log aktivitas.
class DurationFormatter {
  const DurationFormatter._();

  /// Memformat durasi menjadi "HH:MM:SS" (selalu tampilkan jam, walau 0)
  /// supaya tampilan timer stabil/tidak "melompat" lebar saat lewat jam.
  static String hms(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    return '${_pad(hours)}:${_pad(minutes)}:${_pad(seconds)}';
  }

  /// Memformat durasi menjadi bentuk ringkas yang enak dibaca di kartu
  /// riwayat, mis. "1j 23m" atau "45m" atau "32d" (durasi di bawah 1 menit).
  static String compact(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return minutes > 0 ? '${hours}j ${minutes}m' : '${hours}j';
    }
    if (minutes > 0) {
      return '${minutes}m';
    }
    return '${seconds}d';
  }

  static String _pad(int value) => value.toString().padLeft(2, '0');
}
