import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum BreakMediaType { gif, video, none }

class BreakMediaService {
  static const defaultBreakAsset = 'assets/break/wawa_cat.jpg';
  static const defaultBreakAssetName = 'Wawa cat';

  static const videoExtensions = ['mp4', 'mov', 'webm', 'm4v'];
  static const gifExtensions = ['gif'];
  static const allowedExtensions = [...gifExtensions, ...videoExtensions];

  Future<Directory> _breakDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final breakDir = Directory(p.join(supportDir.path, 'break'));
    if (!await breakDir.exists()) {
      await breakDir.create(recursive: true);
    }
    return breakDir;
  }

  BreakMediaType typeForPath(String path) {
    final extension = p.extension(path).toLowerCase().replaceFirst('.', '');
    if (gifExtensions.contains(extension)) {
      return BreakMediaType.gif;
    }
    if (videoExtensions.contains(extension)) {
      return BreakMediaType.video;
    }
    return BreakMediaType.none;
  }

  Future<BreakMediaSelection?> importMedia() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      allowMultiple: false,
      withData: false,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final pickedPath = result.files.single.path;
    if (pickedPath == null) {
      return null;
    }

    final source = File(pickedPath);
    if (!await source.exists()) {
      return null;
    }

    final mediaType = typeForPath(source.path);
    if (mediaType == BreakMediaType.none) {
      return null;
    }

    final breakDir = await _breakDirectory();
    for (final file in breakDir.listSync().whereType<File>()) {
      await file.delete();
    }

    final extension = p.extension(source.path).toLowerCase();
    final destination = File(p.join(breakDir.path, 'break$extension'));
    await source.copy(destination.path);

    return BreakMediaSelection(
      path: destination.path,
      name: result.files.single.name,
      type: mediaType,
    );
  }

  Future<void> clearStoredMedia() async {
    final breakDir = await _breakDirectory();
    if (await breakDir.exists()) {
      await breakDir.delete(recursive: true);
    }
  }

  Future<BreakMediaSelection?> loadStoredMedia(
    String? savedPath,
    String? savedName,
    String? savedType,
  ) async {
    if (savedPath == null || savedPath.isEmpty) {
      return null;
    }

    final file = File(savedPath);
    if (!await file.exists()) {
      return null;
    }

    final type = _parseType(savedType) ?? typeForPath(savedPath);

    return BreakMediaSelection(
      path: savedPath,
      name: savedName ?? p.basename(savedPath),
      type: type,
    );
  }

  BreakMediaType? _parseType(String? value) {
    switch (value) {
      case 'gif':
        return BreakMediaType.gif;
      case 'video':
        return BreakMediaType.video;
      default:
        return null;
    }
  }
}

class BreakMediaSelection {
  const BreakMediaSelection({
    required this.path,
    required this.name,
    required this.type,
  });

  final String path;
  final String name;
  final BreakMediaType type;

  String get typeKey {
    switch (type) {
      case BreakMediaType.gif:
        return 'gif';
      case BreakMediaType.video:
        return 'video';
      case BreakMediaType.none:
        return 'none';
    }
  }
}
