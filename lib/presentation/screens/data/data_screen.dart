import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/backup/lfmr_codec.dart';
import '../../../data/export/export_tables.dart';
import '../../../data/export/export_writers.dart';
import '../../providers/data_providers.dart';
import 'backup_dialogs.dart';

enum _ExportFormat { csv, xlsx }

/// Layar "Data & Backup": backup/pulihkan file .lfmr dan bagikan data
/// sebagai CSV atau XLSX.
class DataScreen extends ConsumerStatefulWidget {
  const DataScreen({super.key});

  @override
  ConsumerState<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends ConsumerState<DataScreen> {
  static const _xlsxMime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  final Set<ExportDataset> _selected = {...ExportDataset.values};
  _ExportFormat _format = _ExportFormat.xlsx;
  String _delimiter = ';';

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Menjalankan [task] sambil menampilkan dialog loading yang tidak bisa
  /// ditutup user.
  Future<T> _withProgress<T>(String message, Future<T> Function() task) async {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (context) => PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(message)),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      return await task();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  static String _stamp() => DateFormat('yyyyMMdd-HHmm').format(DateTime.now());

  // ---------------------------------------------------------------- Backup

  Future<void> _createBackup() async {
    final options = await showDialog<BackupOptions>(
      context: context,
      builder: (context) => const BackupOptionsDialog(),
    );
    if (options == null || !mounted) return;

    final Uint8List bytes;
    String? recoveryCode;
    try {
      final payload = await ref.read(backupServiceProvider).buildPayload();
      if (options.password == null) {
        bytes = await LfmrCodec.encode(payload);
      } else {
        recoveryCode = LfmrCodec.generateRecoveryCode();
        final code = recoveryCode;
        bytes = await _withProgress(
          'Mengenkripsi backup...',
          () => LfmrCodec.encode(
            payload,
            password: options.password,
            recoveryCode: code,
          ),
        );
      }
    } catch (e) {
      _snack('Gagal membuat backup: $e');
      return;
    }
    if (!mounted) return;

    if (recoveryCode != null) {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => RecoveryCodeDialog(code: recoveryCode!),
      );
      if (saved != true) {
        _snack('Backup dibatalkan.');
        return;
      }
    }

    await _saveBackupFile(bytes, 'LifeMora-${_stamp()}.lfmr');
  }

  Future<void> _saveBackupFile(Uint8List bytes, String fileName) async {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan backup',
        fileName: fileName,
        bytes: bytes,
      );
      if (path == null) {
        _snack('Penyimpanan dibatalkan. Backup belum tersimpan.');
        return;
      }
      // Di desktop, file_picker hanya mengembalikan path, tidak menulis.
      if (!Platform.isAndroid && !Platform.isIOS) {
        await File(path).writeAsBytes(bytes);
      }
      _snack('Backup tersimpan: $fileName');
    } catch (_) {
      // Cadangan: kirim lewat share sheet bila dialog simpan tidak tersedia.
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(file.path, name: fileName)]);
      } catch (e) {
        _snack('Gagal menyimpan backup: $e');
      }
    }
  }

  Future<void> _restore() async {
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
    } catch (e) {
      _snack('Gagal membuka pemilih file: $e');
      return;
    }
    if (picked == null || picked.files.isEmpty || !mounted) return;

    final fileBytes = picked.files.single.bytes;
    if (fileBytes == null) {
      _snack('File tidak bisa dibaca.');
      return;
    }

    try {
      final info = LfmrCodec.inspect(fileBytes);
      final Uint8List? payload;
      if (info.encrypted) {
        payload = await showDialog<Uint8List>(
          context: context,
          barrierDismissible: false,
          builder: (context) => UnlockBackupDialog(fileBytes: fileBytes),
        );
      } else {
        payload = await LfmrCodec.decode(fileBytes);
      }
      if (payload == null || !mounted) return;

      final service = ref.read(backupServiceProvider);
      final snapshot = service.parsePayload(payload);

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => RestoreConfirmDialog(summary: snapshot.summary),
      );
      if (confirmed != true || !mounted) return;

      await _withProgress(
        'Memulihkan data...',
        () => service.restore(snapshot),
      );
      _snack('Data berhasil dipulihkan.');
    } on LfmrFormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Gagal memulihkan: $e');
    }
  }

  // ----------------------------------------------------------------- Share

  Future<void> _share() async {
    if (_selected.isEmpty) {
      _snack('Pilih minimal satu data.');
      return;
    }
    try {
      final files = await _withProgress('Menyiapkan file...', () async {
        final builder = ref.read(exportTableBuilderProvider);
        final tables = <ExportTable>[];
        for (final dataset in ExportDataset.values) {
          if (_selected.contains(dataset)) {
            tables.add(await builder.build(dataset));
          }
        }
        final dir = await getTemporaryDirectory();
        final stamp = _stamp();
        final result = <XFile>[];

        if (_format == _ExportFormat.xlsx) {
          final name = 'LifeMora-$stamp.xlsx';
          final file = File('${dir.path}/$name');
          await file.writeAsBytes(ExportWriters.xlsx(tables));
          result.add(XFile(file.path, name: name, mimeType: _xlsxMime));
        } else {
          for (final table in tables) {
            final name =
                'LifeMora-${table.name.replaceAll(' ', '-')}-$stamp.csv';
            final file = File('${dir.path}/$name');
            await file.writeAsBytes(
              ExportWriters.csv(table, delimiter: _delimiter),
            );
            result.add(XFile(file.path, name: name, mimeType: 'text/csv'));
          }
        }
        return result;
      });
      if (!mounted) return;
      await Share.shareXFiles(files, subject: 'Data LifeMora');
    } catch (e) {
      _snack('Gagal membagikan data: $e');
    }
  }

  // ----------------------------------------------------------------- Build

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Data & Backup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Backup & pulihkan',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Simpan seluruh data ke satu file .lfmr, dengan atau '
                    'tanpa password. Semua proses terjadi di perangkat '
                    'ini, tanpa internet.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _createBackup,
                        icon: const Icon(Icons.lock_outline),
                        label: const Text('Buat backup'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _restore,
                        icon: const Icon(Icons.restore),
                        label: const Text('Pulihkan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bagikan data',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ekspor ke tabel yang mudah dibaca di Excel atau Google '
                    'Sheets. Ini bukan backup, jadi tidak bisa dipulihkan '
                    'ke aplikasi.',
                  ),
                  const SizedBox(height: 8),
                  for (final dataset in ExportDataset.values)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(dataset.label),
                      subtitle: Text(dataset.description),
                      value: _selected.contains(dataset),
                      onChanged: (v) => setState(() {
                        if (v ?? false) {
                          _selected.add(dataset);
                        } else {
                          _selected.remove(dataset);
                        }
                      }),
                    ),
                  const SizedBox(height: 8),
                  SegmentedButton<_ExportFormat>(
                    segments: const [
                      ButtonSegment(
                        value: _ExportFormat.xlsx,
                        label: Text('XLSX (1 file)'),
                      ),
                      ButtonSegment(
                        value: _ExportFormat.csv,
                        label: Text('CSV'),
                      ),
                    ],
                    selected: {_format},
                    onSelectionChanged: (s) =>
                        setState(() => _format = s.first),
                  ),
                  if (_format == _ExportFormat.csv) ...[
                    const SizedBox(height: 12),
                    const Text('Pemisah kolom'),
                    const SizedBox(height: 4),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: ';',
                          label: Text('Titik koma ;'),
                        ),
                        ButtonSegment(value: ',', label: Text('Koma ,')),
                      ],
                      selected: {_delimiter},
                      onSelectionChanged: (s) =>
                          setState(() => _delimiter = s.first),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Excel berbahasa Indonesia umumnya butuh titik koma. '
                      'Pakai koma untuk Google Sheets versi bahasa Inggris.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Bagikan'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
