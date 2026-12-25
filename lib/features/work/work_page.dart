import 'dart:ui' as ui;

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tr.dart';
import '../../data/project.dart';
import '../../data/providers.dart';
import '../calibrate/calibrate_page.dart';
import '../threads/threads_page.dart';
import 'chart_painter.dart';
import 'decode.dart';
import 'stats_sheet.dart';

enum WorkTool { mark, move, pin }

class WorkPage extends ConsumerStatefulWidget {
  const WorkPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends ConsumerState<WorkPage> {
  late final Projects _projects = ref.read(projectsProvider.notifier);
  late final Future<void> Function(bool) _wakeLock;
  late final AppLifecycleListener _lifecycle;

  final _cache = DoneCache();
  final _watch = Stopwatch();
  DateTime _sessionStart = DateTime.now();
  WorkLog? _baseLog;
  int _startDone = 0;

  var _history = History();
  var _tool = WorkTool.mark;
  var _showGuide = true;
  CellPos? _focus;

  ViewTransform? _view;
  Size _size = Size.zero;
  ui.Image? _image;

  var _pointers = 0;
  var _multiTouch = false;
  Offset _downAt = Offset.zero;
  double _lastScale = 1;
  DoneGrid? _stroke;
  CellPos? _last;
  var _erasing = false;

  @override
  void initState() {
    super.initState();
    _projects;
    _wakeLock = ref.read(wakeLockProvider);
    _restartSession();
    _watch.start();
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        _watch.stop();
        _saveSession();
      },
      onResume: () {
        _watch.start();
        _applyWakeLock();
      },
    );
    _applyWakeLock();
    _loadImage();
  }

  void _restartSession() {
    final project = ref.read(projectProvider(widget.id));
    _sessionStart = DateTime.now();
    _baseLog = project?.log;
    _startDone = project?.progress.done.doneCount ?? 0;
    _watch.reset();
  }

  Future<void> _applyWakeLock() async {
    final on = await ref.read(keepAwakeProvider.future);
    if (mounted) await _wakeLock(on);
  }

  Future<void> _loadImage() async {
    final id = widget.id;
    try {
      final repository = await ref.read(repositoryProvider.future);
      final bytes = await repository.image(id);
      if (!mounted) return;
      if (bytes == null) return _imageFailed();
      final image = await decodeImage(bytes);
      if (mounted) {
        setState(() => _image = image);
      } else {
        image.dispose();
      }
    } on Exception catch (error) {
      debugPrint('Chart image did not decode: $error');
      if (mounted) _imageFailed();
    }
  }

  void _imageFailed() => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        context.t('Could not open the chart image.', '도안 이미지를 열지 못했습니다.'),
      ),
    ),
  );

  /// Keeps the running session in the log, so that it survives a killed app.
  Project _withSession(Project project) {
    final base = _baseLog;
    if (base == null) return project;
    final stitches = project.progress.done.doneCount - _startDone;
    if (_watch.elapsed.inSeconds < 60 && stitches <= 0) {
      return identical(project.log, base)
          ? project
          : project.copyWith(log: base);
    }
    return project.copyWith(
      log: base.add(
        WorkSession(
          start: _sessionStart,
          duration: _watch.elapsed,
          stitches: stitches < 0 ? 0 : stitches,
        ),
      ),
    );
  }

  Future<void> _saveSession() => _projects.edit(widget.id, _withSession);

  void _setProgress(ChartProgress Function(ChartProgress) change) {
    _projects.edit(
      widget.id,
      (p) => _withSession(p.copyWith(progress: change(p.progress))),
    );
  }

  @override
  void dispose() {
    _watch.stop();
    // Providers cannot change while the widget tree is being torn down.
    Future.microtask(() {
      if (_projects.isAlive) _saveSession();
    });
    _wakeLock(false);
    _lifecycle.dispose();
    _cache.dispose();
    _image?.dispose();
    super.dispose();
  }

  Point2 _point(Offset o) => Point2(o.dx, o.dy);

  CellPos? _cellAt(Project project, Offset local) =>
      project.calibration.cellAtScreen(_point(local), _view!);

  void _paintTo(Project project, Offset local) {
    final cell = _cellAt(project, local);
    if (cell != null) {
      _stroke = _stroke!.mark(cellLine(_last ?? cell, cell), done: !_erasing);
      _focus = cell;
    }
    _last = cell;
  }

  void _commit(DoneGrid before, DoneGrid after) {
    _history = _history.record(before, after);
    _setProgress((p) => p.copyWith(done: after));
  }

  void _onTap(Project project, Offset local) {
    final cell = _cellAt(project, local);
    if (cell == null) return;
    setState(() => _focus = cell);
    switch (_tool) {
      case WorkTool.mark:
        final done = project.progress.done;
        _commit(done, done.toggle(cell));
      case WorkTool.pin:
        _setProgress(
          (p) => p.pin == cell
              ? p.copyWith(clearPin: true)
              : p.copyWith(pin: cell),
        );
      case WorkTool.move:
        break;
    }
  }

  void _onScaleStart(Project project, ScaleStartDetails details) {
    _lastScale = 1;
    if (_multiTouch || details.pointerCount > 1 || _tool != WorkTool.mark) {
      return;
    }
    final first = _cellAt(project, _downAt);
    _erasing = first != null && project.progress.done.isDone(first);
    _stroke = project.progress.done;
    _last = null;
    setState(() {
      _paintTo(project, _downAt);
      _paintTo(project, details.localFocalPoint);
    });
  }

  void _onScaleUpdate(Project project, ScaleUpdateDetails details) {
    setState(() {
      if (_stroke != null) {
        _paintTo(project, details.localFocalPoint);
        return;
      }
      final factor = details.scale / _lastScale;
      _lastScale = details.scale;
      var view = _view!.pan(
        details.focalPointDelta.dx,
        details.focalPointDelta.dy,
      );
      if (factor != 1 && factor > 0) {
        view = view.zoomAt(_point(details.localFocalPoint), factor);
      }
      _view = view;
    });
  }

  void _onScaleEnd(Project project) {
    final stroke = _stroke;
    if (stroke == null) return;
    setState(() => _stroke = null);
    _commit(project.progress.done, stroke);
  }

  void _undo(Project project, {bool redo = false}) {
    final done = project.progress.done;
    final step = redo ? _history.redo(done) : _history.undo(done);
    if (step == null) return;
    setState(() => _history = step.history);
    _setProgress((p) => p.copyWith(done: step.grid));
  }

  void _zoom(double factor) => setState(
    () => _view = _view?.zoomAt(
      Point2(_size.width / 2, _size.height / 2),
      factor,
    ),
  );

  void _fit(Project project) {
    final fit = fitImage(
      _size.width,
      _size.height,
      project.imageWidth,
      project.imageHeight,
    );
    _view = ViewTransform(scale: fit.scale, offset: Point2(fit.dx, fit.dy));
  }

  void _goNext(Project project) {
    final next = project.progress.nextCell();
    if (next == null) return;
    final center = project.calibration.cellCenter(next);
    final a = project.calibration.gridToImage(
      next.column.toDouble(),
      next.row.toDouble(),
    );
    final b = project.calibration.gridToImage(
      next.column + 1,
      next.row.toDouble(),
    );
    final cellWidth = (offsetOf(a) - offsetOf(b)).distance;
    final current = _view!.scale;
    final scale = current * cellWidth < 24
        ? (24 / cellWidth).clamp(0.05, 50.0)
        : current;
    setState(() {
      _focus = next;
      _showGuide = true;
      _view = ViewTransform(
        scale: scale,
        offset: Point2(
          _size.width / 2 - center.x * scale,
          _size.height / 2 - center.y * scale,
        ),
      );
    });
  }

  Future<void> _realign(Project project) async {
    await _saveSession();
    if (!mounted) return;
    await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => CalibratePage.edit(project: project)),
    );
    if (!mounted) return;
    final now = ref.read(projectProvider(widget.id));
    if (now != null && !identical(now.calibration, project.calibration)) {
      setState(() {
        _history = History();
        _focus = null;
        _restartSession();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(projectProvider(widget.id));
    if (project == null) return const Scaffold();
    final keepAwake = ref.watch(keepAwakeProvider).value ?? true;
    final colors = Theme.of(context).colorScheme;
    final done = _stroke ?? project.progress.done;
    final guide = _focus ?? project.progress.pin;
    final tally = project.progress.overall;
    return Scaffold(
      appBar: AppBar(
        title: Text(project.name),
        actions: [
          IconButton(
            tooltip: context.t('Threads', '실 목록'),
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ThreadsPage(id: widget.id),
              ),
            ),
          ),
          IconButton(
            tooltip: context.t('Progress and time', '진행·작업 시간'),
            icon: const Icon(Icons.bar_chart),
            onPressed: () async {
              await _saveSession();
              if (context.mounted) showStats(context, widget.id);
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'guide':
                  setState(() => _showGuide = !_showGuide);
                case 'awake':
                  await ref.read(keepAwakeProvider.notifier).set(!keepAwake);
                  if (mounted) await _wakeLock(!keepAwake);
                case 'align':
                  await _realign(project);
              }
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem(
                value: 'guide',
                checked: _showGuide,
                child: Text(context.t('Row and column guides', '가로·세로 안내선')),
              ),
              CheckedPopupMenuItem(
                value: 'awake',
                checked: keepAwake,
                child: Text(context.t('Keep screen on', '화면 켜 두기')),
              ),
              PopupMenuItem(
                value: 'align',
                child: Text(context.t('Adjust grid', '격자 다시 맞추기')),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(value: tally.percent / 100),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${tally.percent.toStringAsFixed(1)}% '
                          '(${tally.done}/${tally.total})',
                      if (guide != null)
                        context.t(
                          'Row ${guide.row + 1}, column ${guide.column + 1}',
                          '${guide.row + 1}행 ${guide.column + 1}열',
                        ),
                    ].join(' · '),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _size = constraints.biggest;
                  if (_view == null) _fit(project);
                  return Listener(
                    onPointerDown: (event) {
                      _pointers++;
                      if (_pointers == 1) {
                        _downAt = event.localPosition;
                      } else {
                        // A second finger means zooming, not stitching.
                        _multiTouch = true;
                        if (_stroke != null) setState(() => _stroke = null);
                      }
                    },
                    onPointerUp: (_) => _release(),
                    onPointerCancel: (_) => _release(),
                    child: GestureDetector(
                      key: const Key('chart'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _onTap(project, d.localPosition),
                      onScaleStart: (d) => _onScaleStart(project, d),
                      onScaleUpdate: (d) => _onScaleUpdate(project, d),
                      onScaleEnd: (_) => _onScaleEnd(project),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: ChartPainter(
                          image: _image,
                          grid: project.calibration,
                          done: done,
                          view: _view!,
                          cache: _cache,
                          guide: _showGuide ? guide : null,
                          pin: project.progress.pin,
                          accent: colors.primary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<WorkTool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: WorkTool.mark,
                          icon: const Icon(Icons.check_box_outlined),
                          label: Text(context.t('Mark', '표시')),
                        ),
                        ButtonSegment(
                          value: WorkTool.move,
                          icon: const Icon(Icons.pan_tool_outlined),
                          label: Text(context.t('Move', '이동')),
                        ),
                        ButtonSegment(
                          value: WorkTool.pin,
                          icon: const Icon(Icons.push_pin_outlined),
                          label: Text(context.t('Pin', '여기까지')),
                        ),
                      ],
                      selected: {_tool},
                      onSelectionChanged: (s) =>
                          setState(() => _tool = s.single),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: context.t('Undo', '실행 취소'),
                        icon: const Icon(Icons.undo),
                        onPressed: _history.undoCount == 0
                            ? null
                            : () => _undo(project),
                      ),
                      IconButton(
                        tooltip: context.t('Redo', '다시 실행'),
                        icon: const Icon(Icons.redo),
                        onPressed: _history.redoCount == 0
                            ? null
                            : () => _undo(project, redo: true),
                      ),
                      IconButton(
                        tooltip: context.t('Zoom out', '축소'),
                        icon: const Icon(Icons.zoom_out),
                        onPressed: () => _zoom(1 / 1.5),
                      ),
                      IconButton(
                        tooltip: context.t('Zoom in', '확대'),
                        icon: const Icon(Icons.zoom_in),
                        onPressed: () => _zoom(1.5),
                      ),
                      IconButton(
                        tooltip: context.t('Fit to screen', '화면에 맞추기'),
                        icon: const Icon(Icons.fit_screen_outlined),
                        onPressed: () => setState(() => _fit(project)),
                      ),
                      IconButton(
                        tooltip: context.t('Next stitch', '다음 칸으로'),
                        icon: const Icon(Icons.my_location),
                        onPressed: tally.isComplete
                            ? null
                            : () => _goNext(project),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _release() {
    if (_pointers > 0) _pointers--;
    if (_pointers == 0) _multiTouch = false;
  }
}
