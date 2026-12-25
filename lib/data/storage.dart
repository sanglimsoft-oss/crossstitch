import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crossstitch_core/crossstitch_core.dart';

import 'project.dart';

/// Where project files live. Paths look like `folder/name`.
abstract interface class Storage {
  Future<List<String>> folders();
  Future<Uint8List?> read(String path);
  Future<void> write(String path, Uint8List bytes);
  Future<void> deleteFolder(String folder);
}

class FileStorage implements Storage {
  FileStorage(this.root);

  final Directory root;

  @override
  Future<List<String>> folders() async {
    if (!await root.exists()) return [];
    return [
      await for (final entry in root.list())
        if (entry is Directory)
          entry.uri.pathSegments.lastWhere((s) => s != ''),
    ];
  }

  @override
  Future<Uint8List?> read(String path) async {
    final file = File('${root.path}/$path');
    return await file.exists() ? file.readAsBytes() : null;
  }

  /// Writes through a temporary file so that a killed app keeps the old copy.
  @override
  Future<void> write(String path, Uint8List bytes) async {
    final file = File('${root.path}/$path');
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<void> deleteFolder(String folder) async {
    final directory = Directory('${root.path}/$folder');
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}

/// Reads and writes [Project]s. Writes run one at a time, in call order.
class ProjectRepository {
  ProjectRepository(this.storage);

  final Storage storage;
  Future<void> _queue = Future.value();

  Future<void> _enqueue(Future<void> Function() job) {
    final next = _queue.then((_) => job());
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _writeJson(String path, Object json) =>
      storage.write(path, Uint8List.fromList(utf8.encode(jsonEncode(json))));

  Future<Object?> _readJson(String path) async {
    final bytes = await storage.read(path);
    return bytes == null ? null : jsonDecode(utf8.decode(bytes));
  }

  Future<Uint8List?> image(String id) => storage.read('$id/chart');

  /// All readable projects, newest first. Damaged folders are left untouched.
  Future<List<Project>> loadAll() async {
    final projects = <Project>[];
    for (final id in await storage.folders()) {
      try {
        final project = await _load(id);
        if (project != null) projects.add(project);
      } on Exception {
        // Broken JSON or an unreadable file must not hide the other charts.
        continue;
      }
    }
    return projects..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<Project?> _load(String id) async {
    final meta = await _readJson('$id/project.json');
    final progress = await _readJson('$id/progress.json');
    if (meta is! Map<String, Object?> || progress == null) return null;
    final threads = await _optional('$id/threads.json', ThreadList.fromJson);
    final log = await _optional('$id/log.json', WorkLog.fromJson);
    final name = meta['name'], width = meta['width'], height = meta['height'];
    final updated = DateTime.tryParse('${meta['updatedAt']}');
    if (name is! String ||
        width is! int ||
        height is! int ||
        width <= 0 ||
        height <= 0 ||
        updated == null) {
      throw const FormatException('Invalid project');
    }
    final project = Project(
      id: id,
      name: name,
      imageWidth: width,
      imageHeight: height,
      updatedAt: updated,
      calibration: GridCalibration.fromJson(meta['calibration']),
      progress: ChartProgress.fromJson(progress),
      threads: threads,
      log: log,
    );
    // The app can be killed between writing a resized grid and its marks.
    return project.recalibrate(project.calibration);
  }

  /// A damaged thread list or work log must not hide the chart's progress.
  Future<T?> _optional<T>(String path, T Function(Object?) parse) async {
    try {
      final json = await _readJson(path);
      return json == null ? null : parse(json);
    } on Exception {
      return null;
    }
  }

  Future<void> create(Project project, Uint8List image) async {
    await _enqueue(() => storage.write('${project.id}/chart', image));
    await save(project);
  }

  /// Writes the parts of [project] that differ from [previous].
  Future<void> save(Project project, {Project? previous}) => _enqueue(() async {
    final id = project.id;
    if (!identical(project.progress, previous?.progress)) {
      await _writeJson('$id/progress.json', project.progress.toJson());
    }
    if (!identical(project.threads, previous?.threads)) {
      await _writeJson('$id/threads.json', project.threads.toJson());
    }
    if (!identical(project.log, previous?.log)) {
      await _writeJson('$id/log.json', project.log.toJson());
    }
    await _writeJson('$id/project.json', {
      'name': project.name,
      'width': project.imageWidth,
      'height': project.imageHeight,
      'updatedAt': project.updatedAt.toIso8601String(),
      'calibration': project.calibration.toJson(),
    });
  });

  Future<void> delete(String id) => _enqueue(() => storage.deleteFolder(id));

  Future<bool> keepAwake() async {
    final bytes = await storage.read('settings/keep_awake');
    return bytes == null || bytes.firstOrNull == 1;
  }

  Future<void> setKeepAwake(bool value) => _enqueue(
    () => storage.write(
      'settings/keep_awake',
      Uint8List.fromList([value ? 1 : 0]),
    ),
  );
}
