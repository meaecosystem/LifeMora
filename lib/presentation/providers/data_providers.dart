import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup/backup_service.dart';
import '../../data/export/export_tables.dart';
import 'database_provider.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider));
});

final exportTableBuilderProvider = Provider<ExportTableBuilder>((ref) {
  return ExportTableBuilder(ref.watch(databaseProvider));
});
