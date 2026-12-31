import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

Future<File> resolveDefaultDatabaseFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File(p.join(dir.path, 'tanggal_tua_db.sqlite'));
}

/// Builds a standalone `.sqlite` backup file containing committed WAL pages.
/// Prefers `VACUUM INTO` (merges main DB + `-wal` atomically without mutating
/// the source or running Drift migrations), falling back to checkpoint + copy.
Future<File> createEmergencySqliteBackupFile({
  required File sourceDbFile,
  required Directory outputDir,
  required String filename,
}) async {
  if (!sourceDbFile.existsSync()) {
    throw FileSystemException(
      'Berkas database tidak ditemukan.',
      sourceDbFile.path,
    );
  }
  await outputDir.create(recursive: true);
  final destPath = p.join(outputDir.path, filename);
  final destFile = File(destPath);
  if (destFile.existsSync()) {
    await destFile.delete();
  }

  Database? rawDb;
  try {
    rawDb = sqlite3.open(sourceDbFile.path, mode: OpenMode.readWrite);
    final escapedPath = destPath.replaceAll("'", "''");
    try {
      rawDb.execute("VACUUM INTO '$escapedPath'");
      if (destFile.existsSync() && destFile.lengthSync() > 0) {
        return destFile;
      }
    } catch (_) {
      // Fallback to truncating WAL into main DB file before copying.
      rawDb.execute('PRAGMA wal_checkpoint(TRUNCATE);');
    } finally {
      rawDb.close();
      rawDb = null;
    }
    await sourceDbFile.copy(destPath);
    return destFile;
  } catch (_) {
    rawDb?.close();
    // Last-resort raw copy if sqlite3 fails to open a corrupted file.
    await sourceDbFile.copy(destPath);
    return destFile;
  }
}
