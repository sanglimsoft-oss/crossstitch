import 'package:crossstitch/features/work/block_map.dart';
import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping a section picks its first unfinished stitch', (
    tester,
  ) async {
    CellPos? picked;
    final done = DoneGrid(30, 20).mark([const CellPos(10, 0)], done: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 90,
              child: BlockMap(
                progress: ChartProgress(done),
                onPick: (cell) => picked = cell,
              ),
            ),
          ),
        ),
      ),
    );
    final origin = tester.getTopLeft(find.byType(BlockMap));
    await tester.tapAt(origin + const Offset(45, 15));
    expect(picked, const CellPos(11, 0));
  });
}
