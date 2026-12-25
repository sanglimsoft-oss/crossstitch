import 'dart:io';
import 'dart:typed_data';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'project.dart';
import 'storage.dart';

final storageProvider = FutureProvider<Storage>((ref) async {
  final base = await getApplicationDocumentsDirectory();
  return FileStorage(Directory('${base.path}/projects'));
});

final repositoryProvider = FutureProvider<ProjectRepository>(
  (ref) async => ProjectRepository(await ref.watch(storageProvider.future)),
);

/// Turns the keep-screen-on lock on or off.
final wakeLockProvider = Provider<Future<void> Function(bool)>(
  (ref) =>
      (on) => WakelockPlus.toggle(enable: on),
);

final keepAwakeProvider = AsyncNotifierProvider<KeepAwake, bool>(KeepAwake.new);

class KeepAwake extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      (await ref.watch(repositoryProvider.future)).keepAwake();

  Future<void> set(bool value) async {
    state = AsyncData(value);
    await (await ref.read(repositoryProvider.future)).setKeepAwake(value);
  }
}

final chartImageProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>(
      (ref, id) async => (await ref.watch(repositoryProvider.future)).image(id),
    );

final projectsProvider = AsyncNotifierProvider<Projects, List<Project>>(
  Projects.new,
);

final projectProvider = Provider.family<Project?, String>(
  (ref, id) =>
      ref.watch(projectsProvider).value?.where((p) => p.id == id).firstOrNull,
);

class Projects extends AsyncNotifier<List<Project>> {
  late ProjectRepository _repository;

  @override
  Future<List<Project>> build() async {
    _repository = await ref.watch(repositoryProvider.future);
    return _repository.loadAll();
  }

  Future<Project> create({
    required String name,
    required Uint8List image,
    required int width,
    required int height,
    required GridCalibration calibration,
  }) async {
    await future;
    final now = DateTime.now();
    final project = Project(
      id: 'p${now.microsecondsSinceEpoch}',
      name: name,
      imageWidth: width,
      imageHeight: height,
      calibration: calibration,
      progress: ChartProgress(DoneGrid(calibration.columns, calibration.rows)),
      updatedAt: now,
    );
    await _repository.create(project, image);
    // Read again: the list may have changed while the image was written.
    state = AsyncData([project, ...?state.value]);
    return project;
  }

  /// False once the provider has been thrown away.
  bool get isAlive => ref.mounted;

  /// Applies [change] to the current copy of a project and saves it.
  Future<void> edit(String id, Project Function(Project) change) {
    final list = state.value;
    final index = list?.indexWhere((p) => p.id == id) ?? -1;
    if (index < 0) return Future.value();
    final previous = list![index];
    final changed = change(previous);
    if (identical(changed, previous)) return Future.value();
    final next = changed.copyWith(updatedAt: DateTime.now());
    state = AsyncData([...list]..[index] = next);
    return _repository.save(next, previous: previous);
  }

  Future<void> remove(String id) async {
    final list = await future;
    state = AsyncData([...list]..removeWhere((p) => p.id == id));
    await _repository.delete(id);
  }
}
