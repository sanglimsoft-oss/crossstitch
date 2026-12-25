import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

/// Longest side kept for a stored chart image, to bound memory use.
const maxImageSide = 4096;

/// A chart image ready to be stored.
typedef ChartImage = ({Uint8List bytes, int width, int height});

/// A file chosen by the user.
typedef PickedFile = ({String path, String name});

/// An opened PDF. Pages are numbered from 1 and rendered one at a time.
abstract interface class PdfSource {
  int get pageCount;
  Future<ChartImage> render(int page, int longestSide);
  Future<void> close();
}

class ImportService {
  const ImportService();

  /// Opens the system file picker, or the photo picker when [photos] is set.
  Future<PickedFile?> pick({required bool photos}) async {
    final file = await FilePicker.pickFile(
      type: photos ? FileType.image : FileType.custom,
      allowedExtensions: photos
          ? null
          : const ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
    );
    final path = file?.path;
    return path == null ? null : (path: path, name: file!.name);
  }

  Future<PdfSource> openPdf(String path) async =>
      _PdfxSource(await PdfDocument.openFile(path));

  /// Loads an image file, shrinking it if it is very large.
  Future<ChartImage> loadImage(String path) async =>
      normalize(await File(path).readAsBytes());

  Future<ChartImage> normalize(Uint8List bytes) async {
    var shrunk = false;
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (width, height) {
        if (width <= maxImageSide && height <= maxImageSide) {
          return const ui.TargetImageSize();
        }
        shrunk = true;
        return width >= height
            ? const ui.TargetImageSize(width: maxImageSide)
            : const ui.TargetImageSize(height: maxImageSide);
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final stored = shrunk
          ? (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List()
          : bytes;
      return (bytes: stored, width: image.width, height: image.height);
    } finally {
      image.dispose();
    }
  }
}

class _PdfxSource implements PdfSource {
  _PdfxSource(this._document);

  final PdfDocument _document;
  // Android cannot render two pages at once.
  Future<void> _queue = Future.value();

  @override
  int get pageCount => _document.pagesCount;

  @override
  Future<ChartImage> render(int page, int longestSide) {
    final result = _queue.then((_) => _render(page, longestSide));
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<ChartImage> _render(int number, int longestSide) async {
    final page = await _document.getPage(number);
    try {
      final scale =
          longestSide / (page.width > page.height ? page.width : page.height);
      final image = await page.render(
        width: page.width * scale,
        height: page.height * scale,
        format: PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      if (image == null) throw const FormatException('Page did not render');
      return (
        bytes: image.bytes,
        width: image.width ?? (page.width * scale).round(),
        height: image.height ?? (page.height * scale).round(),
      );
    } finally {
      await page.close();
    }
  }

  @override
  Future<void> close() => _queue.then((_) => _document.close());
}

final importServiceProvider = Provider<ImportService>(
  (ref) => const ImportService(),
);
