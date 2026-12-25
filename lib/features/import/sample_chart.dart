import 'dart:ui' as ui;

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/painting.dart';

import '../../data/import_service.dart';

const _side = 30;
const _cell = 32.0;
const _margin = 32.0;
const _size = _side * _cell + _margin * 2;

/// Grid of the built-in example chart.
GridCalibration sampleCalibration() {
  const end = _margin + _side * _cell;
  return GridCalibration(
    topLeft: const Point2(_margin, _margin),
    topRight: const Point2(end, _margin),
    bottomRight: const Point2(end, end),
    bottomLeft: const Point2(_margin, end),
    columns: _side,
    rows: _side,
  );
}

/// Draws the example chart: an original heart motif made for this app.
Future<ChartImage> drawSampleChart() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, _size, _size),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final ink = Paint()
    ..color = const Color(0xFF222222)
    ..strokeWidth = 3
    ..style = PaintingStyle.stroke;
  for (var row = 0; row < _side; row++) {
    for (var column = 0; column < _side; column++) {
      final x = (column + 0.5 - _side / 2) / 11;
      final y = (_side / 2 - row - 0.5) / 11 + 0.1;
      final a = x * x + y * y - 1;
      final value = a * a * a - x * x * y * y * y;
      final rect = Rect.fromLTWH(
        _margin + column * _cell,
        _margin + row * _cell,
        _cell,
        _cell,
      );
      if (value < -0.12) {
        final r = rect.deflate(8);
        canvas
          ..drawLine(r.topLeft, r.bottomRight, ink)
          ..drawLine(r.topRight, r.bottomLeft, ink);
      } else if (value <= 0.02) {
        canvas.drawCircle(rect.center, 8, ink);
      }
    }
  }
  for (var i = 0; i <= _side; i++) {
    final line = Paint()
      ..color = const Color(0xFF777777)
      ..strokeWidth = i % 10 == 0 ? 3 : 1;
    final at = _margin + i * _cell;
    canvas
      ..drawLine(Offset(at, _margin), Offset(at, _size - _margin), line)
      ..drawLine(Offset(_margin, at), Offset(_size - _margin, at), line);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(_size.toInt(), _size.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return (
    bytes: data!.buffer.asUint8List(),
    width: _size.toInt(),
    height: _size.toInt(),
  );
}
