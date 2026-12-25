import 'package:flutter/material.dart';

import '../../core/tr.dart';
import '../../data/import_service.dart';

/// Lets the user choose one page; pops with its number.
class PdfPagePicker extends StatefulWidget {
  const PdfPagePicker({super.key, required this.source});

  final PdfSource source;

  @override
  State<PdfPagePicker> createState() => _PdfPagePickerState();
}

class _PdfPagePickerState extends State<PdfPagePicker> {
  final _thumbnails = <int, Future<ChartImage>>{};

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('Choose a page', '쪽 선택'))),
    body: GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        childAspectRatio: 0.7,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: widget.source.pageCount,
      itemBuilder: (context, index) {
        final page = index + 1;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(page),
            child: Column(
              children: [
                Expanded(
                  child: FutureBuilder(
                    future: _thumbnails.putIfAbsent(
                      page,
                      () => widget.source.render(page, 360),
                    ),
                    builder: (context, snapshot) => switch (snapshot) {
                      AsyncSnapshot(:final data?) => Image.memory(
                        data.bytes,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.description_outlined),
                      ),
                      AsyncSnapshot(hasError: true) => const Icon(
                        Icons.broken_image_outlined,
                      ),
                      _ => const Center(child: CircularProgressIndicator()),
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(context.t('Page $page', '$page쪽')),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
