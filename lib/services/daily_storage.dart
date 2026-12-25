import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Storage boundary so the controller can be tested without touching disk.
abstract class DailyStorage {
  Future<String?> readState();
  Future<void> writeState(String json);
  Future<String> importBackground(String sourcePath);
  Future<void> deleteFile(String path);
  Future<bool> exists(String path);
}

class FileDailyStorage implements DailyStorage {
  FileDailyStorage({Future<Directory> Function()? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<File> _stateFile() async {
    final dir = await _directoryProvider();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}daily_state.json');
  }

  @override
  Future<String?> readState() async {
    final file = await _stateFile();
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> writeState(String json) async {
    final file = await _stateFile();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(json, flush: true);
    if (await file.exists()) await file.delete();
    await temp.rename(file.path);
  }

  @override
  Future<String> importBackground(String sourcePath) async {
    final dir = await _directoryProvider();
    await dir.create(recursive: true);
    final source = File(sourcePath);
    if (!await source.exists()) throw const FileSystemException('所选照片已无法读取');
    final rawExt = source.path.contains('.')
        ? source.path.split('.').last.toLowerCase()
        : 'jpg';
    final ext = const {'jpg', 'jpeg', 'png', 'webp', 'gif'}.contains(rawExt)
        ? rawExt
        : 'jpg';
    final target = File(
      '${dir.path}${Platform.pathSeparator}background_${DateTime.now().microsecondsSinceEpoch}.$ext',
    );
    await source.copy(target.path);
    return target.path;
  }

  @override
  Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<bool> exists(String path) => File(path).exists();
}
