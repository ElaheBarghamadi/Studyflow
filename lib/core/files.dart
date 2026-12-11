import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

/// One file the user picked, already copied into the app's own folder.
typedef PickedFile = ({String path, String name, bool isImage});

const _imageExtensions = {
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'heif',
};

bool isImageName(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return false;
  return _imageExtensions.contains(name.substring(dot + 1).toLowerCase());
}

/// `<documents>/StudyFlow Attachments`, created on first use.
Future<Directory> attachmentsDirectory() async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory('${dir.path}/StudyFlow Attachments');
  if (!folder.existsSync()) await folder.create(recursive: true);
  return folder;
}

/// Copies a picked file into the app folder and returns its new location.
///
/// Copying (instead of storing the picker's path) is what makes attachments
/// reliable: Android hands out temporary paths that vanish, and the file has
/// to be ours before it can be backed up.
Future<String> storeCopy(File source, String name) async {
  final folder = await attachmentsDirectory();
  final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final file = File(
    '${folder.path}/${DateTime.now().microsecondsSinceEpoch}-$safe',
  );
  await source.copy(file.path);
  return file.path;
}

/// Opens an image-and-document picker and stores every chosen file.
/// Returns an empty list when the user cancels.
Future<List<PickedFile>> pickAttachments() async {
  final files = await openFiles();
  final out = <PickedFile>[];
  for (final x in files) {
    try {
      final path = await storeCopy(File(x.path), x.name);
      out.add((path: path, name: x.name, isImage: isImageName(x.name)));
    } catch (_) {
      // A file the OS will not let us read is skipped, not fatal.
    }
  }
  return out;
}

/// Best-effort delete: a missing file is not an error.
Future<void> deleteFileQuietly(String path) async {
  try {
    final f = File(path);
    if (await f.exists()) await f.delete();
  } catch (_) {}
}

/// A fresh path for a restored attachment, inside the app folder.
Future<String> attachmentPathFor(String name) async {
  final folder = await attachmentsDirectory();
  final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  return '${folder.path}/${DateTime.now().microsecondsSinceEpoch}-$safe';
}
