import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet warna inti LifeMora.
///
/// Warna status roadmap (todo/inProgress/done) dan default warna node/slot
/// juga didefinisikan di sini supaya konsisten di seluruh aplikasi.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF5B4FE5);
  static const Color primaryLight = Color(0xFF8B7FFF);

  static const Color statusTodo = Color(0xFF9AA0AC);
  static const Color statusInProgress = Color(0xFFF5A623);
  static const Color statusDone = Color(0xFF1FA971);

  static const Color lightBackground = Color(0xFFF7F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);

  static const Color darkBackground = Color(0xFF15141F);
  static const Color darkSurface = Color(0xFF1F1E2C);

  /// Palet warna default yang ditawarkan ke pengguna saat memilih warna
  /// node roadmap atau slot jadwal.
  static const List<Color> nodePalette = [
    Color(0xFF5B4FE5), // ungu (primary)
    Color(0xFF2DB8F5), // biru muda
    Color(0xFF1FA971), // hijau
    Color(0xFFF5A623), // oranye
    Color(0xFFE5484D), // merah
    Color(0xFFE54DB0), // pink
  ];
}

/// Definisi tema terang dan gelap untuk seluruh aplikasi.
///
/// Dibuat cukup netral di tahap ini supaya mudah diperluas dengan sistem
/// tema kustom/animasi tambahan nanti (lihat docs/roadmap.md Fase 7).
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppColors.lightBackground,
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryLight,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: AppColors.darkBackground,
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
