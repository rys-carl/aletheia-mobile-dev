import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Manages local image files stored inside the app's private documents folder.
///
/// Relative paths (e.g. `media/<uuid>.jpg`) are stored in SQLite so archives
/// remain portable across devices and backup/restore cycles.
class LocalMediaService {
  LocalMediaService({Future<Directory> Function()? documentsDirProvider})
      : _documentsDirProvider =
            documentsDirProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirProvider;
  final Uuid _uuid = const Uuid();

  Future<Directory> getDocumentsDirectory() => _documentsDirProvider();

  /// Copies a picked image file into `documents/media/<uuid><ext>` and returns
  /// the relative path (`media/<uuid><ext>`).
  Future<String> saveImageFile(String sourcePath) async {
    final docsDir = await _documentsDirProvider();
    final mediaDir = Directory(p.join(docsDir.path, 'media'));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }

    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final fileName = '${_uuid.v4()}$ext';
    final destPath = p.join(mediaDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return p.posix.join('media', fileName);
  }

  /// Resolves a stored relative path (or legacy absolute path) to an absolute
  /// file system path.
  Future<String> resolvePath(String storedPath) async {
    if (p.isAbsolute(storedPath)) return storedPath;
    final docsDir = await _documentsDirProvider();
    return p.joinAll([docsDir.path, ...p.posix.split(storedPath)]);
  }

  /// Deletes a stored relative media file if it exists on disk.
  Future<void> deleteRelativeFile(String? storedPath) async {
    if (storedPath == null || storedPath.isEmpty) return;
    final absPath = await resolvePath(storedPath);
    final file = File(absPath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
