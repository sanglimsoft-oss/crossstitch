import 'dart:ui' as ui;

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';

Offset offsetOf(Point2 p) => Offset(p.x, p.y);

Path quad(GridCalibration grid, num left, num top, num right, num bottom) {
  Offset at(num c, num r) =>
      offsetOf(grid.gridToImage(c.toDouble(), r.toDouble()));
  return Path()..addPolygon([
    at(left, top),
    at(right, top),
    at(right, bottom),
    at(left, bottom),
  ], true);
}

/// Draws grid lines in image coordinates.
void paintGrid(Canvas canvas, GridCalibration grid, Color color, double scale) {
  final cellPixels =
      (offsetOf(grid.topRight) - offsetOf(grid.topLeft)).distance /
      grid.columns *
      scale;
  Paint line(bool major) => Paint()
    ..color = color.withValues(alpha: major ? 0.9 : 0.4)
    ..strokeWidth = (major ? 1.6 : 0.8) / scale;
  final thick = line(true), thin = line(false);
  void lines(int count, Offset Function(int) from, Offset Function(int) to) {
    for (var i = 0; i <= count; i++) {
      final major = i % 10 == 0 || i == count;
      if (!major && cellPixels < 8) continue;
      canvas.drawLine(from(i), to(i), major ? thick : thin);
    }
  }

  lines(
    grid.columns,
    (i) => offsetOf(grid.gridToImage(i.toDouble(), 0)),
    (i) => offsetOf(grid.gridToImage(i.toDouble(), grid.rows.toDouble())),
  );
  lines(
    grid.rows,
    (i) => offsetOf(grid.gridToImage(0, i.toDouble())),
    (i) => offsetOf(grid.gridToImage(grid.columns.toDouble(), i.toDouble())),
  );
}

/// Keeps the drawing of finished cells so that panning and zooming stay cheap.
class DoneCache {
  DoneGrid? _done;
  GridCalibration? _grid;
  ui.Picture? _picture;

  ui.Picture picture(DoneGrid done, GridCalibration grid) {
    final cached = _picture;
    if (cached != null && identical(done, _done) && identical(grid, _grid)) {
      return cached;
    }
    cached?.dispose();
    final columns = done.columns;
    final path = Path();
    var start = -1, end = -1;
    void flush() {
      if (start < 0) return;
      final row = start ~/ columns, left = start % columns;
      path.addPath(
        quad(grid, left, row, left + end - start, row + 1),
        Offset.zero,
      );
    }

    for (final i in done.changedFrom(DoneGrid(columns, done.rows))) {
      if (i == end && i % columns != 0) {
        end++;
      } else {
        flush();
        start = i;
        end = i + 1;
      }
    }
    flush();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawPath(path, Paint()..color = const Color(0x9900897B));
    _done = done;
    _grid = grid;
    return _picture = recorder.endRecording();
  }

  void dispose() => _picture?.dispose();
}

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.image,
    required this.grid,
    required this.done,
    required this.view,
    required this.cache,
    required this.guide,
    required this.pin,
    required this.accent,
  });

  final ui.Image? image;
  final GridCalibration grid;
  final DoneGrid done;
  final ViewTransform view;
  final DoneCache cache;
  final CellPos? guide;
  final CellPos? pin;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(view.offset.x, view.offset.y)
      ..scale(view.scale);
    final picture = image;
    if (picture != null) {
      canvas.drawImage(
        picture,
        Offset.zero,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    paintGrid(canvas, grid, const Color(0xFF546E7A), view.scale);
    canvas.drawPicture(cache.picture(done, grid));
    final focus = guide;
    if (focus != null) {
      final band = Paint()..color = accent.withValues(alpha: 0.18);
      final edge = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / view.scale;
      for (final path in [
        quad(grid, 0, focus.row, grid.columns, focus.row + 1),
        quad(grid, focus.column, 0, focus.column + 1, grid.rows),
      ]) {
        canvas
          ..drawPath(path, band)
          ..drawPath(path, edge);
      }
    }
    final mark = pin;
    if (mark != null) {
      final center = offsetOf(grid.cellCenter(mark));
      canvas
        ..drawPath(
          quad(grid, mark.column, mark.row, mark.column + 1, mark.row + 1),
          Paint()
            ..color = const Color(0xFFD84315)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 / view.scale,
        )
        ..drawCircle(
          center,
          5 / view.scale,
          Paint()..color = const Color(0xFFD84315),
        );
    }
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.image != image ||
      !identical(old.grid, grid) ||
      !identical(old.done, done) ||
      !identical(old.view, view) ||
      old.guide != guide ||
      old.pin != pin ||
      old.accent != accent;
}
