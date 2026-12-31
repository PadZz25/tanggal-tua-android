import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/emergency_backup.dart';
import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../services/backup_export_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';

class LoadFailureScreen extends ConsumerStatefulWidget {
  const LoadFailureScreen({
    super.key,
    required this.onRetry,
    this.databaseFileResolver,
    this.emergencyExporter,
  });

  final VoidCallback onRetry;
  final Future<File> Function()? databaseFileResolver;
  final Future<BackupExportOutcome> Function()? emergencyExporter;

  @override
  ConsumerState<LoadFailureScreen> createState() => _LoadFailureScreenState();
}

class _LoadFailureScreenState extends ConsumerState<LoadFailureScreen> {
  bool _exporting = false;
  String? _feedback;
  bool _isError = false;

  Future<void> _exportEmergencyBackup() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _feedback = null;
      _isError = false;
    });

    try {
      final custom = widget.emergencyExporter;
      if (custom != null) {
        final outcome = await custom();
        if (!mounted) return;
        setState(() {
          _feedback = switch (outcome) {
            BackupExportOutcome.shared => 'Cadangan darurat berhasil dibagikan.',
            BackupExportOutcome.dismissed => 'Ekspor dibatalkan.',
            BackupExportOutcome.failed => 'Gagal mengekspor cadangan darurat.',
          };
          _isError = outcome == BackupExportOutcome.failed;
        });
        return;
      }

      final db = ref.read(databaseProvider);
      final repo = ref.read(repositoryProvider);
      final today = ref.read(todayProvider);
      final shareFiles = ref.read(shareFilesProvider);

      // Try standard JSON backup first; if DB is unreadable via Drift,
      // fall back to a WAL-safe standalone `.sqlite` copy.
      final jsonOutcome = await ref.read(jsonBackupExporterProvider)(
        db: db,
        repo: repo,
        today: today,
        shareFiles: shareFiles,
      );
      if (jsonOutcome != BackupExportOutcome.failed) {
        if (!mounted) return;
        setState(() {
          _feedback = jsonOutcome == BackupExportOutcome.shared
              ? 'Cadangan JSON berhasil dibagikan.'
              : 'Ekspor dibatalkan.';
          _isError = false;
        });
        return;
      }

      final sourceDbFile = await (widget.databaseFileResolver?.call() ??
          resolveDefaultDatabaseFile());
      final tempDir = await getTemporaryDirectory();
      final backupName = 'tanggal-tua-darurat-$today.sqlite';
      final exportedFile = await createEmergencySqliteBackupFile(
        sourceDbFile: sourceDbFile,
        outputDir: tempDir,
        filename: backupName,
      );
      final result = await shareFiles(
        ShareParams(
          files: [
            XFile(
              exportedFile.path,
              mimeType: 'application/octet-stream',
              name: backupName,
            ),
          ],
          text: 'Cadangan Darurat SQLite Tanggal Tua',
        ),
      );
      if (!mounted) return;
      setState(() {
        _feedback = result.status == ShareResultStatus.success
            ? 'Cadangan SQLite darurat berhasil dibagikan.'
            : 'Ekspor dibatalkan.';
        _isError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedback = 'Gagal menyiapkan cadangan darurat.';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: RecehMascot(mood: MascotMood.oops, size: 56),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Gagal memuat data',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Data catatanmu tetap aman dan tidak dihapus. Kamu bisa mengekspor cadangan dulu sebelum mencoba lagi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _exporting ? null : _exportEmergencyBackup,
                    child: Text(
                      _exporting ? 'Menyiapkan cadangan...' : 'Ekspor cadangan',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _exporting ? null : widget.onRetry,
                    child: const Text('Coba lagi'),
                  ),
                  if (_feedback != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _feedback!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _isError ? colors.warmInk : colors.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
