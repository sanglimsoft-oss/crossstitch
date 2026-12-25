import 'dart:convert';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:test/test.dart';

void main() {
  test('totals, sections and rows', () {
    final grid = DoneGrid(25, 12)
        .mark(rectCells(const CellPos(0, 0), const CellPos(24, 0)))
        .mark(const [CellPos(24, 11)]);
    final progress = ChartProgress(grid);
    expect(progress.overall, const Tally(26, 300));
    expect(progress.overall.percent, closeTo(8.6667, 0.001));
    final blocks = progress.blocks();
    expect(blocks, hasLength(6));
    expect(blocks.first.tally, const Tally(10, 100));
    expect(blocks.last.tally, const Tally(1, 10));
    expect(progress.rowTally(0).isComplete, isTrue);
    expect(progress.currentRow, 1);
    expect(() => progress.rowTally(12), throwsRangeError);
  });

  test('next cell follows the pin and wraps', () {
    final grid = DoneGrid(20, 2).mark(const [CellPos(0, 0)]);
    final progress = ChartProgress(grid);
    expect(progress.nextCell(), const CellPos(1, 0));
    final pinned = progress.copyWith(pin: const CellPos(9, 0));
    expect(pinned.currentRow, 0);
    expect(pinned.nextCell(), const CellPos(10, 0));
    // In section order the cell after (9, 0) starts the next section row.
    expect(pinned.nextCell(order: StitchOrder.blocks), const CellPos(0, 1));
    final last = progress.copyWith(pin: const CellPos(19, 1));
    expect(last.nextCell(), const CellPos(1, 0));
    expect(last.copyWith(clearPin: true).pin, isNull);
  });

  test('complete chart', () {
    final progress = ChartProgress(DoneGrid(1, 1).toggle(const CellPos(0, 0)));
    expect(progress.nextCell(), isNull);
    expect(progress.currentRow, isNull);
  });

  test('JSON round trip and bad pin', () {
    final progress = ChartProgress(DoneGrid(3, 3), pin: const CellPos(2, 2));
    final json = progress.toJson();
    expect(ChartProgress.fromJson(jsonDecode(jsonEncode(json))).toJson(), json);
    expect(
        () => ChartProgress.fromJson(<String, Object?>{
              ...json,
              'pin': <String, Object?>{'column': 3, 'row': 0},
            }),
        throwsFormatException);
    expect(() => ChartProgress(DoneGrid(1, 1), pin: const CellPos(1, 0)),
        throwsArgumentError);
  });
}
