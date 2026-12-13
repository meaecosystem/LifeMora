import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../data/repositories/roadmap_repository.dart';
import 'database_provider.dart';

final roadmapRepositoryProvider = Provider<RoadmapRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return RoadmapRepository(db);
});

final roadmapNodesProvider =
    StreamProvider.autoDispose<List<RoadmapNode>>((ref) {
  final repo = ref.watch(roadmapRepositoryProvider);
  return repo.watchNodes();
});

final roadmapConnectionsProvider =
    StreamProvider.autoDispose<List<RoadmapConnection>>((ref) {
  final repo = ref.watch(roadmapRepositoryProvider);
  return repo.watchConnections();
});
