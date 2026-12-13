import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../providers/activity_log_providers.dart';

/// Kartu besar yang tampil ketika ada sesi activity log yang sedang
/// berjalan. Menggantikan tombol "Mulai" sepenuhnya selama sesi ini aktif
/// (lihat docs/data-model.md bagian "Aturan UI/UX Log Aktivitas") --
/// TIDAK ADA tombol mulai baru yang muncul di mana pun selagi widget ini
/// tampil.
///
/// Durasi dihitung ulang setiap detik murni dari selisih waktu terhadap
/// [session.startedAt], bukan counter yang disimpan di state -- sehingga
/// nilainya selalu benar walau widget baru pertama kali dibangun lama
/// setelah sesi dimulai (mis. setelah aplikasi ditutup & dibuka lagi).
class RunningTimerCard extends ConsumerStatefulWidget {
  final ActivityLog session;

  const RunningTimerCard({super.key, required this.session});

  @override
  ConsumerState<RunningTimerCard> createState() => _RunningTimerCardState();
}

class _RunningTimerCardState extends ConsumerState<RunningTimerCard> {
  late final Timer _ticker;
  late final TextEditingController _titleController;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.session.title);
    _updateElapsed();
    // Tick tiap detik hanya untuk me-refresh TAMPILAN. Nilai durasi yang
    // sebenarnya selalu dihitung ulang dari startedAt, jadi timer ini
    // aman dihentikan/tidak berjalan (mis. app di background) tanpa
    // merusak akurasi begitu UI aktif lagi.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateElapsed();
    });
  }

  void _updateElapsed() {
    if (!mounted) return;
    setState(() {
      _elapsed = DateTime.now().difference(widget.session.startedAt);
    });
  }

  @override
  void didUpdateWidget(covariant RunningTimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sinkronkan kolom judul jika sesi aktif berganti (seharusnya jarang
    // terjadi karena hanya ada 1 sesi aktif, tapi tetap dijaga konsisten)
    // atau jika judul berubah dari sumber lain.
    if (oldWidget.session.id != widget.session.id &&
        _titleController.text != widget.session.title) {
      _titleController.text = widget.session.title;
    }
  }

  @override
  void dispose() {
    _ticker.cancel();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _onTitleSubmitted(String value) async {
    final repo = ref.read(activityLogRepositoryProvider);
    await repo.renameActiveSession(widget.session.id, value);
  }

  Future<void> _onStopPressed() async {
    final repo = ref.read(activityLogRepositoryProvider);
    await repo.stopSession(widget.session.id);
  }

  Future<void> _onLapPressed() async {
    final repo = ref.read(activityLogRepositoryProvider);
    await repo.addLap(widget.session.id);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lap ditandai'), duration: Duration(seconds: 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lapsAsync = ref.watch(activityLogLapsProvider(widget.session.id));

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleController,
            onSubmitted: _onTitleSubmitted,
            onEditingComplete: () => _onTitleSubmitted(_titleController.text),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Judul aktivitas',
              hintStyle: TextStyle(color: Colors.white70),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            DurationFormatter.hms(_elapsed),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.bold,
              fontFeatures: [FontFeature.tabularFigures()],
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _onLapPressed,
                icon: const Icon(Icons.flag_outlined, color: Colors.white),
                label: const Text('Lap', style: TextStyle(color: Colors.white)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white70),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(
                onPressed: _onStopPressed,
                icon: const Icon(Icons.stop),
                label: const Text('Stop'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
            ],
          ),
          lapsAsync.when(
            data: (laps) {
              if (laps.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  '${laps.length} lap tercatat',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
