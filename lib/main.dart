import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/screens/home/root_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Wajib dipanggil sebelum DateFormat dengan locale selain en_US dipakai
  // di mana pun (lihat ActivityLogCard, dsb), kalau tidak akan melempar
  // LocaleDataException saat runtime.
  await initializeDateFormatting();
  runApp(const ProviderScope(child: LifeMoraApp()));
}

/// Widget akar aplikasi LifeMora.
class LifeMoraApp extends ConsumerWidget {
  const LifeMoraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      home: const _AppInitializer(child: RootScreen()),
    );
  }
}

/// Titik untuk memastikan hal-hal yang perlu disiapkan sebelum layar utama
/// tampil (mis. seed data awal) sudah selesai, dan untuk bereaksi saat
/// aplikasi kembali dibuka dari background.
///
/// Saat ini belum ada inisialisasi khusus yang dibutuhkan (akan diisi di
/// fase roadmap/jadwal, mis. pengecekan slot jadwal yang aktif saat resume).
/// Strukturnya disiapkan dari awal mengikuti pola project referensi supaya
/// logic semacam itu punya tempat yang jelas nanti, bukan ditambal di
/// berbagai tempat.
class _AppInitializer extends ConsumerStatefulWidget {
  final Widget child;

  const _AppInitializer({required this.child});

  @override
  ConsumerState<_AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends ConsumerState<_AppInitializer>
    with WidgetsBindingObserver {
  late final Future<void> _initFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initFuture = _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Tempat untuk pengecekan saat aplikasi resume dari background,
      // mis. nanti: memastikan sesi activity log yang sedang berjalan
      // masih konsisten.
    }
  }

  Future<void> _initialize() async {
    // Tempat untuk inisialisasi awal, mis. nanti: seed data contoh untuk
    // pengguna baru jika diperlukan.
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return widget.child;
      },
    );
  }
}
