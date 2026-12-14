import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../providers/activity_log_providers.dart';
import 'roadmap_link_confirmation_dialog.dart';

/// Kartu yang tampil ketika TIDAK ADA sesi activity log yang aktif.
///
/// Menyediakan kolom judul (boleh dikosongkan -- akan diisi otomatis
/// dengan pola "Aktivitas N") dan tombol "Mulai". Begitu ditekan, kartu
/// ini akan digantikan oleh RunningTimerCard (lihat RootScreen/
/// ActivityLogScreen).
///
/// Tidak ada dialog konfirmasi untuk tindakan "mulai aktivitas" itu
/// sendiri (sesuai docs/decisions.md). SATU pengecualian: jika judul yang
/// diketik cocok persis dengan judul sebuah node roadmap yang sudah ada,
/// pengguna ditanya dulu apakah mau mengaitkan log ini ke node tersebut
/// (lihat RoadmapLinkConfirmationDialog) -- sesi tetap langsung dimulai
/// begitu pengguna menjawab pertanyaan itu, apa pun jawabannya.
class StartSessionCard extends ConsumerStatefulWidget {
  const StartSessionCard({super.key});

  @override
  ConsumerState<StartSessionCard> createState() => _StartSessionCardState();
}

class _StartSessionCardState extends ConsumerState<StartSessionCard> {
  final _titleController = TextEditingController();
  bool _isStarting = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _onStartPressed() async {
    if (_isStarting) return; // Cegah dobel-tap memicu dua sesi sekaligus.
    setState(() => _isStarting = true);

    try {
      final repo = ref.read(activityLogRepositoryProvider);
      final title = _titleController.text.trim();

      int? linkedRoadmapNodeId;
      if (title.isNotEmpty) {
        final match = await repo.findRoadmapTitleMatch(title);
        if (match != null) {
          if (!mounted) return;
          final shouldLink = await showRoadmapLinkConfirmationDialog(
            context,
            roadmapNodeTitle: match.roadmapNodeTitle,
          );
          if (shouldLink) {
            linkedRoadmapNodeId = match.roadmapNodeId;
          }
        }
      }

      await repo.startSession(
        title: title.isEmpty ? null : title,
        linkedRoadmapNodeId: linkedRoadmapNodeId,
      );
      _titleController.clear();
    } on StateError {
      // Sudah ada sesi aktif (race condition langka, mis. ditekan dari dua
      // tempat nyaris bersamaan). Tidak perlu dialog -- activeSessionProvider
      // akan otomatis menggantikan kartu ini dengan RunningTimerCard begitu
      // stream-nya ter-update, jadi pengguna tetap melihat sesi yang benar.
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Mau mengerjakan apa?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            textAlign: TextAlign.center,
            onSubmitted: (_) => _onStartPressed(),
            decoration: const InputDecoration(
              hintText: 'Judul aktivitas (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isStarting ? null : _onStartPressed,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Mulai'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
