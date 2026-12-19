import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/backup/lfmr_codec.dart';
import '../../../data/backup/backup_service.dart';

/// Pilihan user saat membuat backup. [password] null = tanpa password.
class BackupOptions {
  final String? password;
  const BackupOptions(this.password);
}

/// Dialog opsi backup: dengan atau tanpa password.
class BackupOptionsDialog extends StatefulWidget {
  const BackupOptionsDialog({super.key});

  @override
  State<BackupOptionsDialog> createState() => _BackupOptionsDialogState();
}

class _BackupOptionsDialogState extends State<BackupOptionsDialog> {
  static const int _minPasswordLength = 8;

  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _protect = true;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_protect) {
      Navigator.of(context).pop(const BackupOptions(null));
      return;
    }
    if (_password.text.length < _minPasswordLength) {
      setState(() => _error = 'Password minimal $_minPasswordLength karakter.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi password tidak sama.');
      return;
    }
    Navigator.of(context).pop(BackupOptions(_password.text));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Buat backup'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lindungi dengan password'),
              subtitle: const Text('Isi backup dienkripsi (AES-256)'),
              value: _protect,
              onChanged: (v) => setState(() {
                _protect = v;
                _error = null;
              }),
            ),
            if (_protect) ...[
              TextField(
                controller: _password,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                decoration:
                    const InputDecoration(labelText: 'Ulangi password'),
              ),
              const SizedBox(height: 12),
              Text(
                'Semua offline: tidak ada server dan tidak ada yang bisa '
                'mereset password. Kalau lupa, satu-satunya jalan adalah '
                'kode pemulihan yang akan ditampilkan sekali setelah ini. '
                'Simpan sendiri baik-baik.',
                style: theme.textTheme.bodySmall,
              ),
            ] else
              Text(
                'Tanpa password, siapa pun yang memegang file ini bisa '
                'membaca seluruh datamu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Buat backup')),
      ],
    );
  }
}

/// Menampilkan kode pemulihan SEKALI. Mengembalikan true jika user
/// menyatakan sudah menyimpannya.
class RecoveryCodeDialog extends StatefulWidget {
  final String code;

  const RecoveryCodeDialog({super.key, required this.code});

  @override
  State<RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

class _RecoveryCodeDialogState extends State<RecoveryCodeDialog> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Kode pemulihan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kode ini satu-satunya cara membuka backup kalau kamu lupa '
                'password. Aplikasi tidak menyimpannya dan tidak akan '
                'menampilkannya lagi. Catat atau simpan di tempat aman '
                '(bukan di file yang sama dengan backup).',
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  widget.code,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: widget.code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Kode disalin.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Salin'),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _saved,
                onChanged: (v) => setState(() => _saved = v ?? false),
                title: const Text('Saya sudah menyimpan kode ini'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batalkan backup'),
          ),
          FilledButton(
            onPressed: _saved ? () => Navigator.of(context).pop(true) : null,
            child: const Text('Lanjut simpan'),
          ),
        ],
      ),
    );
  }
}

/// Meminta password atau kode pemulihan, lalu membuka file. Mengembalikan
/// payload JSON hasil dekripsi, atau null jika dibatalkan.
class UnlockBackupDialog extends StatefulWidget {
  final Uint8List fileBytes;

  const UnlockBackupDialog({super.key, required this.fileBytes});

  @override
  State<UnlockBackupDialog> createState() => _UnlockBackupDialogState();
}

class _UnlockBackupDialogState extends State<UnlockBackupDialog> {
  final _secret = TextEditingController();
  bool _useRecovery = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _secret.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final text = _secret.text;
    if (text.isEmpty) {
      setState(() => _error = 'Isi dulu.');
      return;
    }
    if (_useRecovery && !LfmrCodec.isValidRecoveryCode(text)) {
      setState(
        () => _error = 'Kode pemulihan harus 25 karakter (huruf/angka).',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = await LfmrCodec.decode(
        widget.fileBytes,
        password: _useRecovery ? null : text,
        recoveryCode: _useRecovery ? text : null,
      );
      if (mounted) Navigator.of(context).pop(payload);
    } on LfmrWrongSecretException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _useRecovery
              ? 'Kode pemulihan salah.'
              : 'Password salah.';
        });
      }
    } on LfmrFormatException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Backup terkunci'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Password')),
                ButtonSegment(value: true, label: Text('Kode pemulihan')),
              ],
              selected: {_useRecovery},
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() {
                        _useRecovery = s.first;
                        _secret.clear();
                        _error = null;
                      }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _secret,
              enabled: !_busy,
              obscureText: !_useRecovery && _obscure,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: _useRecovery
                  ? TextCapitalization.characters
                  : TextCapitalization.none,
              onSubmitted: (_) => _unlock(),
              decoration: InputDecoration(
                labelText: _useRecovery ? 'Kode pemulihan' : 'Password',
                hintText: _useRecovery ? 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX' : null,
                suffixIcon: _useRecovery
                    ? null
                    : IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility : Icons.visibility_off,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Text('Membuka backup...'),
                  ],
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy ? null : _unlock,
          child: const Text('Buka'),
        ),
      ],
    );
  }
}

/// Konfirmasi sebelum memulihkan: menampilkan isi backup dan memperingatkan
/// bahwa data saat ini akan diganti seluruhnya.
class RestoreConfirmDialog extends StatelessWidget {
  final BackupSummary summary;

  const RestoreConfirmDialog({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = summary.createdAt;
    final date =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return AlertDialog(
      title: const Text('Pulihkan backup?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Backup dibuat: $date'),
            const SizedBox(height: 8),
            Text('• ${summary.nodes} node, ${summary.connections} koneksi'),
            Text(
              '• ${summary.slots} slot jadwal, ${summary.checklistItems} tugas',
            ),
            Text('• ${summary.events} event kalender'),
            Text('• ${summary.logs} log aktivitas, ${summary.laps} lap'),
            const SizedBox(height: 16),
            Text(
              'Semua data yang ada sekarang akan DIGANTI dengan isi backup '
              'ini dan tidak bisa dikembalikan. Kalau ragu, buat backup '
              'data sekarang dulu.',
              style: TextStyle(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
          ),
          child: const Text('Ganti semua data'),
        ),
      ],
    );
  }
}
