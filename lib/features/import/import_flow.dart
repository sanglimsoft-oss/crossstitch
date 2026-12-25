import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tr.dart';
import '../../data/import_service.dart';
import '../../data/providers.dart';
import '../calibrate/calibrate_page.dart';
import '../work/work_page.dart';
import 'pdf_page_picker.dart';
import 'sample_chart.dart';

// Reading a large file takes a while; a second tap must not start another.
var _busy = false;

/// Asks for a source, then picks a chart and moves on to grid alignment.
Future<void> importChart(BuildContext context, WidgetRef ref) async {
  if (_busy) return;
  final photos = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: Text(context.t('PDF or image file', 'PDF·이미지 파일')),
              onTap: () => Navigator.of(context).pop(false),
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: Text(context.t('Photo library', '사진 보관함')),
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    ),
  );
  if (photos == null || !context.mounted) return;
  final service = ref.read(importServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  final failed = context.t(
    'Could not open this file. Password-protected PDFs and some image '
        'formats are not supported.',
    '파일을 열 수 없습니다. 암호가 걸린 PDF 와 일부 이미지 형식은 지원하지 않습니다.',
  );
  if (_busy) return;
  _busy = true;
  try {
    final file = await service.pick(photos: photos);
    if (file == null || !context.mounted) return;
    final ChartImage image;
    if (file.name.toLowerCase().endsWith('.pdf')) {
      final source = await service.openPdf(file.path);
      try {
        if (!context.mounted) return;
        final page = source.pageCount == 1
            ? 1
            : await Navigator.of(context).push<int>(
                MaterialPageRoute(
                  builder: (_) => PdfPagePicker(source: source),
                ),
              );
        if (page == null) return;
        image = await source.render(page, maxImageSide);
      } finally {
        await source.close();
      }
    } else {
      image = await service.loadImage(file.path);
    }
    if (!context.mounted) return;
    _busy = false;
    final name = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CalibratePage.create(image: image, name: name),
      ),
    );
    if (id != null && context.mounted) openProject(context, id);
  } on Object catch (error) {
    // Native decoders report failures with many different types.
    debugPrint('Import failed: $error');
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  } finally {
    _busy = false;
  }
}

/// Adds the built-in example chart and opens it.
Future<void> addSample(BuildContext context, WidgetRef ref) async {
  if (_busy) return;
  _busy = true;
  final name = context.t('Sample heart', '예시 하트');
  final failed = context.t('Could not save.', '저장하지 못했습니다.');
  final messenger = ScaffoldMessenger.of(context);
  final projects = ref.read(projectsProvider.notifier);
  try {
    final image = await drawSampleChart();
    final project = await projects.create(
      name: name,
      image: image.bytes,
      width: image.width,
      height: image.height,
      calibration: sampleCalibration(),
    );
    if (context.mounted) openProject(context, project.id);
  } on Exception catch (error) {
    debugPrint('Sample failed: $error');
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  } finally {
    _busy = false;
  }
}

void openProject(BuildContext context, String id) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => WorkPage(id: id)));
