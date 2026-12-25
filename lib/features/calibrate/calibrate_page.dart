import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tr.dart';
import '../../data/import_service.dart';
import '../../data/project.dart';
import '../../data/providers.dart';
import '../work/chart_painter.dart';
import '../work/decode.dart';

/// Lines the stitch grid up with the chart image. Pops with the project id.
class CalibratePage extends ConsumerStatefulWidget {
  const CalibratePage.create({
    super.key,
    required ChartImage this.image,
    required String this.name,
  }) : project = null;

  const CalibratePage.edit({super.key, required Project this.project})
    : image = null,
      name = null;

  final ChartImage? image;
  final String? name;
  final Project? project;

  @override
  ConsumerState<CalibratePage> createState() => _CalibratePageState();
}

class _CalibratePageState extends ConsumerState<CalibratePage> {
  late final int _width = widget.image?.width ?? widget.project!.imageWidth;
  late final int _height = widget.image?.height ?? widget.project!.imageHeight;
  late final _name = TextEditingController(text: widget.name);
  late final _columns = TextEditingController(
    text: '${widget.project?.calibration.columns ?? 50}',
  );
  late final _rows = TextEditingController(
    text: '${widget.project?.calibration.rows ?? 50}',
  );
  late GridCalibration _grid = widget.project?.calibration ?? _initial(50, 50);

  ViewTransform? _view;
  ui.Image? _image;
  int? _corner;
  Offset? _finger;
  Offset _grab = Offset.zero;
  Offset _downAt = Offset.zero;
  double _lastScale = 1;
  var _saving = false;

  GridCalibration _initial(int columns, int rows) {
    final dx = _width * 0.08, dy = _height * 0.08;
    return GridCalibration(
      topLeft: Point2(dx, dy),
      topRight: Point2(_width - dx, dy),
      bottomRight: Point2(_width - dx, _height - dy),
      bottomLeft: Point2(dx, _height - dy),
      columns: columns,
      rows: rows,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final picked = widget.image?.bytes;
    final id = widget.project?.id;
    try {
      final bytes =
          picked ??
          await (await ref.read(repositoryProvider.future)).image(id!);
      if (bytes == null || !mounted) return;
      final image = await decodeImage(bytes);
      if (mounted) {
        setState(() => _image = image);
      } else {
        image.dispose();
      }
    } on Exception catch (error) {
      debugPrint('Chart image did not decode: $error');
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    _name.dispose();
    _columns.dispose();
    _rows.dispose();
    super.dispose();
  }

  List<Point2> get _corners => [
    _grid.topLeft,
    _grid.topRight,
    _grid.bottomRight,
    _grid.bottomLeft,
  ];

  int? _count(TextEditingController controller) {
    final value = int.tryParse(controller.text);
    return value != null && value >= 1 && value <= maxChartSide ? value : null;
  }

  void _countsChanged() {
    final columns = _count(_columns), rows = _count(_rows);
    setState(() {
      if (columns != null && rows != null) {
        _grid = _grid.copyWith(columns: columns, rows: rows);
      }
    });
  }

  void _moveCorner(int index, Offset screen) {
    final p = _view!.toImage(Point2(screen.dx, screen.dy));
    final point = Point2(
      p.x.clamp(0, _width.toDouble()),
      p.y.clamp(0, _height.toDouble()),
    );
    try {
      _grid = switch (index) {
        0 => _grid.copyWith(topLeft: point),
        1 => _grid.copyWith(topRight: point),
        2 => _grid.copyWith(bottomRight: point),
        _ => _grid.copyWith(bottomLeft: point),
      };
    } on ArgumentError {
      // The corner would fold the grid over itself; keep the last good one.
    }
  }

  void _start(ScaleStartDetails details) {
    _lastScale = 1;
    _corner = null;
    if (details.pointerCount > 1) return;
    var best = 40.0;
    for (final (index, corner) in _corners.indexed) {
      final at = offsetOf(_view!.toScreen(corner));
      final distance = (at - _downAt).distance;
      if (distance < best) {
        best = distance;
        _corner = index;
        _grab = at - _downAt;
      }
    }
  }

  void _update(ScaleUpdateDetails details) {
    setState(() {
      final corner = _corner;
      if (corner != null && details.pointerCount == 1) {
        _finger = details.localFocalPoint;
        _moveCorner(corner, details.localFocalPoint + _grab);
        return;
      }
      final factor = details.scale / _lastScale;
      _lastScale = details.scale;
      var view = _view!.pan(
        details.focalPointDelta.dx,
        details.focalPointDelta.dy,
      );
      if (factor != 1 && factor > 0) {
        view = view.zoomAt(
          Point2(details.localFocalPoint.dx, details.localFocalPoint.dy),
          factor,
        );
      }
      _view = view;
    });
  }

  Future<void> _save() async {
    if (_count(_columns) == null || _count(_rows) == null || _saving) return;
    final notifier = ref.read(projectsProvider.notifier);
    final project = widget.project;
    final navigator = Navigator.of(context);
    final untitled = context.t('Chart', '도안');
    if (project != null) {
      final old = project.calibration;
      final shrinks = _grid.columns < old.columns || _grid.rows < old.rows;
      if (shrinks && project.progress.done.doneCount > 0) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(context.t('Make the grid smaller?', '격자를 줄일까요?')),
            content: Text(
              context.t(
                'Marks outside the new size will be removed.',
                '새 크기를 벗어난 완료 표시는 지워집니다.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(context.t('Cancel', '취소')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(context.t('Continue', '계속')),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
    }
    setState(() => _saving = true);
    try {
      if (project != null) {
        await notifier.edit(project.id, (p) => p.recalibrate(_grid));
        navigator.pop(project.id);
      } else {
        final name = _name.text.trim();
        final created = await notifier.create(
          name: name.isEmpty ? untitled : name,
          image: widget.image!.bytes,
          width: _width,
          height: _height,
          calibration: _grid,
        );
        navigator.pop(created.id);
      }
    } on Exception catch (error) {
      debugPrint('Save failed: $error');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('Could not save.', '저장하지 못했습니다.'))),
      );
    }
  }

  Widget _countField(TextEditingController controller, String label) =>
      Expanded(
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            errorText: _count(controller) == null ? '1–$maxChartSide' : null,
          ),
          onChanged: (_) => _countsChanged(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final valid = _count(_columns) != null && _count(_rows) != null;
    // Leaving while saving would make the pop after it close the wrong page.
    return PopScope(canPop: !_saving, child: _page(context, valid));
  }

  Widget _page(BuildContext context, bool valid) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Line up the grid', '격자 맞추기')),
        actions: [
          TextButton(
            onPressed: valid && !_saving ? _save : null,
            child: Text(context.t('Save', '저장')),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, outer) {
            return Column(
              children: [
                Expanded(child: _viewport()),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(0, outer.maxHeight * 0.6),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.t(
                            'Drag the four dots onto the corners of the chart, '
                                'then enter the number of stitches.',
                            '점 네 개를 도안 격자의 모서리에 끌어다 놓고 칸 수를 입력하세요.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _countField(_columns, context.t('Columns', '가로 칸')),
                            const SizedBox(width: 12),
                            _countField(_rows, context.t('Rows', '세로 칸')),
                          ],
                        ),
                        if (widget.project == null) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _name,
                            maxLength: 60,
                            decoration: InputDecoration(
                              labelText: context.t('Name', '이름'),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _viewport() => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (_view == null && size.height > 0) {
        final fit = fitImage(size.width, size.height, _width, _height);
        _view = ViewTransform(scale: fit.scale, offset: Point2(fit.dx, fit.dy));
      }
      final view = _view ?? ViewTransform();
      final finger = _finger;
      return Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: (e) => _downAt = e.localPosition,
              child: GestureDetector(
                key: const Key('corners'),
                behavior: HitTestBehavior.opaque,
                onScaleStart: _start,
                onScaleUpdate: _update,
                onScaleEnd: (_) => setState(() => _finger = null),
                child: CustomPaint(
                  painter: _CalibrationPainter(
                    _image,
                    _grid,
                    view,
                    Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
          if (finger != null && _corner != null)
            _magnifier(size, offsetOf(view.toScreen(_corners[_corner!]))),
        ],
      );
    },
  );

  // Shows the area around the dragged corner, which the finger hides.
  Widget _magnifier(Size size, Offset corner) {
    const side = 110.0;
    final left = corner.dx < size.width / 2 ? size.width - side - 8 : 8.0;
    final center = Offset(left + side / 2, 8 + side / 2);
    return Positioned(
      left: left,
      top: 8,
      child: IgnorePointer(
        child: RawMagnifier(
          size: const Size(side, side),
          magnificationScale: 2.5,
          focalPointOffset: corner - center,
          decoration: const MagnifierDecoration(
            shape: CircleBorder(
              side: BorderSide(color: Color(0xFF546E7A), width: 2),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalibrationPainter extends CustomPainter {
  _CalibrationPainter(this.image, this.grid, this.view, this.color);

  final ui.Image? image;
  final GridCalibration grid;
  final ViewTransform view;
  final Color color;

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
    paintGrid(canvas, grid, color, view.scale);
    for (final corner in [
      grid.topLeft,
      grid.topRight,
      grid.bottomRight,
      grid.bottomLeft,
    ]) {
      canvas
        ..drawCircle(
          offsetOf(corner),
          12 / view.scale,
          Paint()..color = color.withValues(alpha: 0.35),
        )
        ..drawCircle(offsetOf(corner), 3 / view.scale, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CalibrationPainter old) =>
      old.image != image ||
      !identical(old.grid, grid) ||
      !identical(old.view, view) ||
      old.color != color;
}
