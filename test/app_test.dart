import 'dart:typed_data';

import 'package:crossstitch/app.dart';
import 'package:crossstitch/data/project.dart';
import 'package:crossstitch/data/providers.dart';
import 'package:crossstitch/data/storage.dart';
import 'package:crossstitch/features/calibrate/calibrate_page.dart';
import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

class MemoryStorage implements Storage {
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

const _longName =
    'A very long chart name that has to wrap or be cut off 아주 긴 도안 이름';

Project _project({int side = 10}) => Project(
  id: 'p1',
  name: _longName,
  imageWidth: 100,
  imageHeight: 100,
  updatedAt: DateTime(2026),
  calibration: GridCalibration(
    topLeft: const Point2(0, 0),
    topRight: const Point2(100, 0),
    bottomRight: const Point2(100, 100),
    bottomLeft: const Point2(0, 100),
    columns: side,
    rows: side,
  ),
  progress: ChartProgress(DoneGrid(side, side)),
);

Future<MemoryStorage> _pump(
  WidgetTester tester, {
  Project? project,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final storage = MemoryStorage();
  if (project != null) {
    await ProjectRepository(storage).create(project, Uint8List(0));
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageProvider.overrideWith((ref) => storage),
        wakeLockProvider.overrideWithValue((_) async {}),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
  return storage;
}

void main() {
  for (final locale in const [Locale('en'), Locale('ko')]) {
    testWidgets('screens fit a small phone in $locale', (tester) async {
      await _pump(tester, project: _project(), locale: locale);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(_longName));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.palette_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ActionDot));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a tapped stitch is saved and can be undone', (tester) async {
    final storage = await _pump(tester, project: _project());
    await tester.tap(find.text(_longName));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chart')));
    await tester.pumpAndSettle();
    var saved = (await ProjectRepository(storage).loadAll()).single;
    expect(saved.progress.done.doneCount, 1);
    expect(saved.log.totalStitches, 1);

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    saved = (await ProjectRepository(storage).loadAll()).single;
    expect(saved.progress.done.doneCount, 0);
  });

  testWidgets('dragging marks a run of stitches', (tester) async {
    final storage = await _pump(tester, project: _project());
    await tester.tap(find.text(_longName));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byKey(const Key('chart')));
    await tester.dragFrom(center - const Offset(100, 0), const Offset(200, 0));
    await tester.pumpAndSettle();
    final saved = (await ProjectRepository(storage).loadAll()).single;
    expect(saved.progress.done.doneCount, greaterThan(3));
  });

  testWidgets('a thread can be added', (tester) async {
    final storage = await _pump(tester, project: _project());
    await tester.tap(find.text(_longName));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.palette_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ActionDot));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('threadNumber')), 'A-1');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = (await ProjectRepository(storage).loadAll()).single;
    expect(saved.threads.threads.single.number, 'A-1');
  });

  testWidgets('grid alignment fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: CalibratePage.create(
            image: (bytes: Uint8List(0), width: 1000, height: 800),
            name: _longName,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('corners')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('damaged files do not hide progress or other charts', () async {
    final storage = MemoryStorage();
    final repository = ProjectRepository(storage);
    await repository.create(_project(), Uint8List(0));
    storage.files['p1/threads.json'] = Uint8List.fromList([123]);
    storage.files['p1/log.json'] = Uint8List.fromList([0xff]);
    storage.files['broken/project.json'] = Uint8List.fromList([123]);
    final loaded = (await repository.loadAll()).single;
    expect(loaded.id, 'p1');
    expect(loaded.threads.threads, isEmpty);
    expect(loaded.log.sessions, isEmpty);
  });

  test('marks saved for another grid size are fitted on load', () async {
    final storage = MemoryStorage();
    final repository = ProjectRepository(storage);
    await repository.create(_project(side: 20), Uint8List(0));
    final marks = storage.files['p1/progress.json']!;
    await repository.create(_project(), Uint8List(0));
    storage.files['p1/progress.json'] = marks;
    final loaded = (await repository.loadAll()).single;
    expect(loaded.progress.done.columns, 10);
    expect(loaded.progress.done.rows, 10);
  });

  test('a smaller grid keeps the marks that still fit', () {
    final base = _project();
    final marked = base.copyWith(
      progress: ChartProgress(
        base.progress.done.mark(const [CellPos(1, 1), CellPos(9, 9)]),
      ),
    );
    final next = marked.recalibrate(marked.calibration.copyWith(columns: 5));
    expect(next.progress.done.doneCount, 1);
  });
}
