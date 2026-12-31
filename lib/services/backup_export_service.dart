import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database.dart';
import '../data/export_import.dart';
import '../data/repositories.dart';

typedef ShareFilesCallback = Future<ShareResult> Function(ShareParams params);

typedef JsonBackupExporter = Future<BackupExportOutcome> Function({
  required AppDatabase db,
  required TanggalTuaRepository repo,
  required String today,
  required ShareFilesCallback shareFiles,
  String? nowIso,
  Directory? tempDir,
});

enum BackupExportOutcome { shared, dismissed, failed }

/// Exports JSON and only persists `lastExportAt` (clearing any snooze)
/// when the share sheet reports [ShareResultStatus.success].
Future<BackupExportOutcome> exportAndShareJsonBackup({
  required AppDatabase db,
  required TanggalTuaRepository repo,
  required String today,
  required ShareFilesCallback shareFiles,
  String? nowIso,
  Directory? tempDir,
}) async {
  try {
    final exportedAt = nowIso ?? DateTime.now().toIso8601String();
    final content = await exportToJson(
      db,
      nowIso: exportedAt,
      updateLastExport: false,
    );
    final dir = tempDir ?? await getTemporaryDirectory();
    final name = 'tanggal-tua-backup-$today.json';
    final file = File(p.join(dir.path, name));
    await file.writeAsString(content, flush: true);

    final result = await shareFiles(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json', name: name)],
        text: 'Cadangan JSON Tanggal Tua',
      ),
    );
    if (result.status == ShareResultStatus.success) {
      await repo.updateSettings(
        SettingsEntriesCompanion(
          lastExportAt: Value(exportedAt),
          backupSnoozeUntil: const Value(null),
        ),
      );
      return BackupExportOutcome.shared;
    }
    return BackupExportOutcome.dismissed;
  } catch (_) {
    return BackupExportOutcome.failed;
  }
}

Future<BackupExportOutcome> exportAndShareCsv({
  required AppDatabase db,
  required String today,
  required ShareFilesCallback shareFiles,
  Directory? tempDir,
}) async {
  try {
    final content = await exportToCsv(db);
    final dir = tempDir ?? await getTemporaryDirectory();
    final name = 'tanggal-tua-transaksi-$today.csv';
    final file = File(p.join(dir.path, name));
    await file.writeAsString(content, flush: true);

    final result = await shareFiles(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: name)],
        text: 'Ekspor CSV Tanggal Tua',
      ),
    );
    if (result.status == ShareResultStatus.success) {
      return BackupExportOutcome.shared;
    }
    return BackupExportOutcome.dismissed;
  } catch (_) {
    return BackupExportOutcome.failed;
  }
}
