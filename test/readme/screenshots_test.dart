// Walks through the main screens with made-up data. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'dart:typed_data';

import 'package:crossstitch/app.dart';
import 'package:crossstitch/data/project.dart';
import 'package:crossstitch/data/providers.dart';
import 'package:crossstitch/data/storage.dart';
import 'package:crossstitch/features/import/sample_chart.dart';
import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot.dart';

class _Storage implements Storage {
  final files = <String, Uint8List>{};

  @override
  Future<List<String>> folders() async =>
      {for (final path in files.keys) path.split('/').first}.toList();

  @override
  Future<Uint8List?> read(String path) async => files[path];

  @override
  Future<void> write(String path, Uint8List bytes) async => files[path] = bytes;

  @override
  Future<void> deleteFolder(String folder) async =>
      files.removeWhere((path, _) => path.startsWith('$folder/'));
}

Project _project(String id, String name, int day, int doneRows) {
  final calibration = sampleCalibration();
  final columns = calibration.columns, rows = calibration.rows;
  return Project(
    id: id,
    name: name,
    imageWidth: 1024,
    imageHeight: 1024,
    updatedAt: DateTime(2026, 12, day),
    calibration: calibration,
    progress: ChartProgress(
      DoneGrid(columns, rows).mark([
        for (var row = 0; row < doneRows; row++)
          for (var column = 0; column < columns; column++) CellPos(column, row),
      ]),
    ),
    threads: ThreadList([
      Thread(number: '1', name: 'Rose red', color: 0xC0394B, owned: true),
      Thread(number: '2', name: 'Blush pink', color: 0xE79AA6, owned: true),
      Thread(number: '3', name: 'Leaf green', color: 0x4F8A5B),
      Thread(number: '4', name: 'Soft cream', color: 0xF1E6CF, owned: true),
      Thread(number: '5', name: 'Night blue', color: 0x2E3F6E),
    ]),
    log: WorkLog([
      for (var i = 0; i < 5; i++)
        WorkSession(
          start: DateTime(2026, 12, day - 4 + i, 20),
          duration: Duration(minutes: 35 + i * 5),
          stitches: doneRows * columns ~/ 5,
        ),
    ]),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final storage = _Storage();
    await tester.runAsync(() async {
      final chart = await drawSampleChart();
      final repository = ProjectRepository(storage);
      for (final project in [
        _project('p1', 'Heart sampler', 19, 13),
        _project('p2', 'Cushion cover', 12, 24),
        _project('p3', 'Gift bookmark', 5, 4),
      ]) {
        await repository.create(project, chart.bytes);
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWith((ref) => storage),
          wakeLockProvider.overrideWithValue((_) async {}),
        ],
        child: const App(),
      ),
    );
    await _settle(tester);
    await saveShot(tester, 'home');

    await tester.tap(find.text('Heart sampler'));
    await _settle(tester);
    await saveShot(tester, 'work');

    await tester.tap(find.byIcon(Icons.palette_outlined));
    await _settle(tester);
    await saveShot(tester, 'threads');
  });
}
