import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../data/repositories/schedule_repository.dart';
import 'database_provider.dart';

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => ScheduleRepository(ref.watch(databaseProvider)),
);

final slotsByDayProvider = StreamProvider.autoDispose
    .family<List<ScheduleSlot>, int>(
  (ref, day) => ref.watch(scheduleRepositoryProvider).watchSlots(day),
);

final openItemsProvider = StreamProvider.autoDispose
    .family<List<ScheduleChecklistItem>, int>(
  (ref, slotId) => ref.watch(scheduleRepositoryProvider).watchOpenItems(slotId),
);
