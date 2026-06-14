import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AlarmSoundService {
  static const allowedExtensions = ['mp3', 'wav', 'm4a', 'aac', 'aiff', 'aif', 'caf'];

  Future<Directory> _alarmDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final alarmDir = Directory(p.join(supportDir.path, 'alarm'));
    if (!await alarmDir.exists()) {
      await alarmDir.create(recursive: true);
    }
    return alarmDir;
  }

  Future<AlarmSoundSelection?> importSound() async {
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

    final alarmDir = await _alarmDirectory();
    for (final file in alarmDir.listSync().whereType<File>()) {
      await file.delete();
    }

    final extension = p.extension(source.path).toLowerCase();
    final destination = File(p.join(alarmDir.path, 'alarm$extension'));
    await source.copy(destination.path);

    return AlarmSoundSelection(
      path: destination.path,
      name: result.files.single.name,
    );
  }

  Future<void> clearStoredSound() async {
    final alarmDir = await _alarmDirectory();
    if (await alarmDir.exists()) {
      await alarmDir.delete(recursive: true);
    }
  }

  Future<AlarmSoundSelection?> loadStoredSound(String? savedPath, String? savedName) async {
    if (savedPath == null || savedPath.isEmpty) {
      return null;
    }

    final file = File(savedPath);
    if (!await file.exists()) {
      return null;
    }

    return AlarmSoundSelection(
      path: savedPath,
      name: savedName ?? p.basename(savedPath),
    );
  }
}

class AlarmSoundSelection {
  const AlarmSoundSelection({
    required this.path,
    required this.name,
  });

  final String path;
  final String name;
}
