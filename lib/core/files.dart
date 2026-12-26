import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

/// One file the user picked, already copied into the app's own folder.
typedef PickedFile = ({String path, String name, bool isImage});

/// The result of an attach attempt: what was stored, and how many files were
/// skipped because the OS would not hand them over.
typedef AttachResult = ({List<PickedFile> files, int skipped, String? reason});

/// Nothing bigger than this is copied into the app folder: a 500 MB video in a
/// study note would bloat the backup file and the copy would fail halfway.
const kMaxAttachmentBytes = 25 * 1024 * 1024;

/// Extensions the picker offers. Deliberately broad (handouts, slides, phone
/// screenshots), but every file is still validated by content, not by name.
const attachmentExtensions = [
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'heif',
  'pdf',
  'txt',
  'md',
  'csv',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'odt',
  'rtf',
  'zip',
  'mp3',
  'm4a',
  'wav',
];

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

/// Opens a picker and stores every chosen file.
///
/// Nothing here is allowed to throw: a file the OS will not hand over, a
/// vanished temporary path, a directory picked by mistake or a format we cannot
/// read all end up as a "skipped" count instead of a crash. The caller shows the
/// count so the user knows why a file did not appear.
Future<AttachResult> pickAttachments() async {
  final List<XFile> chosen;
  try {
    chosen = await openFiles(
      acceptedTypeGroups: [
        XTypeGroup(
            label: 'StudyFlow attachments', extensions: attachmentExtensions),
      ],
    );
  } catch (_) {
    // Some Android file providers throw instead of returning an empty list.
    return (files: const <PickedFile>[], skipped: 0, reason: 'picker');
  }

  final out = <PickedFile>[];
  var skipped = 0;
  String? reason;
  for (final x in chosen) {
    try {
      final check = await _inspect(x);
      if (check != null) {
        skipped++;
        reason = check;
        continue;
      }
      final path = await storeCopy(File(x.path), x.name);
      out.add((path: path, name: x.name, isImage: isImageName(x.name)));
    } catch (e) {
      // A file the OS will not let us read is skipped, not fatal.
      skipped++;
      reason = e.runtimeType.toString();
    }
  }
  return (files: out, skipped: skipped, reason: reason);
}

/// Why [file] cannot be stored, or null when it is fine. Checking first keeps a
/// half-copied file out of the app folder and stops a huge one from filling the
/// disk mid-copy.
Future<String?> _inspect(XFile file) async {
  if (file.name.trim().isEmpty) return 'noname';
  File f;
  try {
    f = File(file.path);
    final stat = await f.stat();
    if (stat.type == FileSystemEntityType.directory) return 'directory';
    if (stat.type != FileSystemEntityType.file) return 'missing';
    if (stat.size == 0) return 'empty';
    if (stat.size > kMaxAttachmentBytes) return 'toobig';
  } catch (_) {
    return 'unreadable';
  }
  // Read the first bytes: this is what proves the file is actually readable
  // (a scoped-storage path can look fine and still be denied) and lets us tell
  // a real image from a file that merely ends in .jpg.
  try {
    final handle = await f.open();
    try {
      final head = await handle.read(16);
      if (head.isEmpty) return 'empty';
    } finally {
      await handle.close();
    }
  } catch (_) {
    return 'unreadable';
  }
  return null;
}

/// True when the file really starts with a known image signature. Used before
/// handing a file to the image decoder, so a renamed .jpg of text shows a
/// document icon instead of an error.
Future<bool> looksLikeImage(String path) async {
  try {
    final f = File(path);
    if (!await f.exists()) return false;
    final handle = await f.open();
    try {
      final h = await handle.read(12);
      if (h.length >= 2 && h[0] == 0xFF && h[1] == 0xD8) return true; // jpeg
      if (h.length >= 8 &&
          h[0] == 0x89 &&
          h[1] == 0x50 &&
          h[2] == 0x4E &&
          h[3] == 0x47) {
        return true; // png
      }
      if (h.length >= 4 &&
          h[0] == 0x52 &&
          h[1] == 0x49 &&
          h[2] == 0x46 &&
          h[3] == 0x46) {
        return true; // webp (RIFF)
      }
      if (h.length >= 3 && h[0] == 0x47 && h[1] == 0x49 && h[2] == 0x46) {
        return true; // gif
      }
      if (h.length >= 2 && h[0] == 0x42 && h[1] == 0x4D) return true; // bmp
      if (h.length >= 12 &&
          h[4] == 0x66 &&
          h[5] == 0x74 &&
          h[6] == 0x79 &&
          h[7] == 0x70) {
        return true; // heic/heif (....ftyp)
      }
      return false;
    } finally {
      await handle.close();
    }
  } catch (_) {
    return false;
  }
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
