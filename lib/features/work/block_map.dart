import 'dart:math' as math;

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';

import '../../core/tr.dart';

/// The smallest side of one section on screen.
const _minSide = 28.0;

/// The chart as 10 by 10 sections, darker the more of each is finished.
class BlockMap extends StatelessWidget {
  const BlockMap({super.key, required this.progress, required this.onPick});

  final ChartProgress progress;

  /// Called with the first unfinished stitch of the tapped section, or its top
  /// left stitch when nothing is left there.
  final ValueChanged<CellPos> onPick;

  @override
  Widget build(BuildContext context) {
    final blocks = progress.blocks();
    final columns = blocks.last.column + 1;
    final rows = blocks.last.row + 1;
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.max(
          _minSide,
          math.min(48.0, constraints.maxWidth / columns),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Semantics(
            label: context.t('Section progress map', '구역별 진행 지도'),
            child: GestureDetector(
              onTapUp: (details) {
                final column = details.localPosition.dx ~/ side;
                final row = details.localPosition.dy ~/ side;
                if (column < 0 || column >= columns || row < 0 || row >= rows) {
                  return;
                }
                onPick(_target(column, row));
              },
              child: CustomPaint(
                size: Size(side * columns, side * rows),
                painter: _Painter(
                  blocks,
                  side,
                  colors.surfaceContainerHighest,
                  colors.primary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  CellPos _target(int column, int row) {
    const size = ChartProgress.blockSize;
    final done = progress.done;
    final left = column * size;
    final top = row * size;
    for (var r = top; r < math.min(top + size, done.rows); r++) {
      for (var c = left; c < math.min(left + size, done.columns); c++) {
        if (!done.isDone(CellPos(c, r))) return CellPos(c, r);
      }
    }
    return CellPos(left, top);
  }
}

class _Painter extends CustomPainter {
  const _Painter(this.blocks, this.side, this.empty, this.full);

  final List<BlockTally> blocks;
  final double side;
  final Color empty;
  final Color full;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final block in blocks) {
      paint.color = Color.lerp(empty, full, block.tally.percent / 100)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            block.column * side + 1,
            block.row * side + 1,
            side - 2,
            side - 2,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Painter old) =>
      old.blocks != blocks ||
      old.side != side ||
      old.empty != empty ||
      old.full != full;
}
