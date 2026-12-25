import 'dart:typed_data';
import 'dart:ui' as ui;

Future<ui.Image> decodeImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

/// View that shows the whole image centred in an area.
({double scale, double dx, double dy}) fitImage(
  double width,
  double height,
  int imageWidth,
  int imageHeight,
) {
  final sx = width / imageWidth, sy = height / imageHeight;
  final scale = ((sx < sy ? sx : sy) * 0.96).clamp(0.05, 50.0);
  return (
    scale: scale,
    dx: (width - imageWidth * scale) / 2,
    dy: (height - imageHeight * scale) / 2,
  );
}
