import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Where a backup file lives on this machine, resolved once per call: the
/// documents folder on a phone (survives app updates) and the documents folder
/// on Windows.
Future<Directory> backupDirectory() async {
  final dir = await getApplicationDocumentsDirectory();
  final backups = Directory('${dir.path}/StudyFlow Backups');
  if (!backups.existsSync()) await backups.create(recursive: true);
  return backups;
}

/// Writes the JSON backup next to the app's documents and returns the file.
///
/// Files (not the clipboard) are the point: a clipboard backup is one stray
/// copy away from being lost, and it cannot be handed to another device.
Future<File> writeBackup(String json, String fileName) async {
  final dir = await backupDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(json, flush: true);
  return file;
}

/// Offers the backup to the OS share sheet (phone: Drive/WhatsApp/email, which
/// also means "save to Downloads"). On Windows it opens the folder instead, so
/// the file is one drag away from a USB stick or OneDrive.
Future<void> shareBackup(File file,
    {String subject = 'StudyFlow backup'}) async {
  if (Platform.isAndroid || Platform.isIOS) {
    await Share.shareXFiles([XFile(file.path)], subject: subject);
    return;
  }
  if (Platform.isWindows) {
    await Process.run('explorer', ['/select,', file.path]);
  }
}

/// Opens a file picker and returns the chosen backup's text, or null when the
/// user cancels.
Future<({String text, String name})?> pickBackupFile() async {
  const group = XTypeGroup(
    label: 'StudyFlow backup',
    extensions: ['json', 'txt'],
    mimeTypes: ['application/json', 'text/plain'],
  );
  final file = await openFile(acceptedTypeGroups: const [group]);
  if (file == null) return null;
  final text = await file.readAsString();
  return (text: text, name: file.name);
}
