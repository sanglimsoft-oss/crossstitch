import 'dart:convert';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:test/test.dart';

void main() {
  test('drag fills gaps and rectangles span any corners', () {
    expect(cellLine(const CellPos(0, 0), const CellPos(3, 1)), const [
      CellPos(0, 0),
      CellPos(1, 0),
      CellPos(2, 1),
      CellPos(3, 1),
    ]);
    expect(dragCells(const []), isEmpty);
    expect(dragCells(const [CellPos(2, 2)]), hasLength(1));
    expect(dragCells(const [CellPos(0, 0), CellPos(4, 4)]), hasLength(5));
    expect(rectCells(const CellPos(3, 2), const CellPos(1, 1)), hasLength(6));
  });

  test('marking counts each cell once', () {
    final empty = DoneGrid(4, 3);
    final grid = empty.mark(const [
      CellPos(0, 0),
      CellPos(0, 0),
      CellPos(3, 2),
      CellPos(4, 0),
      CellPos(-1, 0),
    ]);
    expect(grid.doneCount, 2);
    expect(empty.doneCount, 0);
    expect(grid.mark(const [CellPos(0, 0)], done: false).doneCount, 1);
    expect(grid.toggle(const CellPos(3, 2)).isDone(const CellPos(3, 2)), false);
    expect(() => DoneGrid(0, 1), throwsRangeError);
  });

  test('run-length base64', () {
    // Runs 0, 1, 299: the leading empty run means the first cell is done.
    final grid = DoneGrid(300, 1).mark(const [CellPos(0, 0)]);
    final json = grid.toJson();
    expect(base64.decode(json['data']! as String), [0, 1, 0xab, 0x02]);
    final back = DoneGrid.fromJson(jsonDecode(jsonEncode(json)));
    expect(back.doneCount, 1);
    expect(back.changedFrom(grid), isEmpty);
  });

  test('broken data is rejected', () {
    Map<String, Object?> doc(List<int> runs) => {
          'version': 1,
          'columns': 4,
          'rows': 1,
          'data': base64.encode(runs),
        };
    expect(DoneGrid.fromJson(doc([4])).doneCount, 0);
    for (final runs in [
      <int>[],
      [3],
      [5],
      [2, 0, 2],
      [0x84],
      [0xff, 0xff, 0xff, 0xff, 0xff, 0x01],
    ]) {
      expect(() => DoneGrid.fromJson(doc(runs)), throwsFormatException,
          reason: '$runs');
    }
    expect(
        () => DoneGrid.fromJson(<String, Object?>{
              ...doc([4]),
              'data': '***'
            }),
        throwsFormatException);
  });

  test('undo and redo with a limit', () {
    var grid = DoneGrid(60, 1);
    var history = History();
    for (var i = 0; i < 60; i++) {
      final next = grid.mark([CellPos(i, 0)]);
      history = history.record(grid, next);
      grid = next;
    }
    expect(history.undoCount, 50);
    expect(history.record(grid, grid), same(history));
    expect(history.redo(grid), isNull);
    final step = history.undo(grid)!;
    expect(step.grid.doneCount, 59);
    expect(step.history.redo(step.grid)!.grid.doneCount, 60);
    while (history.undoCount > 0) {
      (history: history, grid: grid) = history.undo(grid)!;
    }
    expect(grid.doneCount, 10);
    expect(history.undo(grid), isNull);
    expect(() => History(limit: 0), throwsArgumentError);
  });
}
