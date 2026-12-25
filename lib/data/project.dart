import 'package:crossstitch_core/crossstitch_core.dart';

/// Largest number of columns or rows the app lets a user enter.
const maxChartSide = 1000;

/// One chart the user is stitching.
class Project {
  Project({
    required this.id,
    required this.name,
    required this.imageWidth,
    required this.imageHeight,
    required this.calibration,
    required this.progress,
    required this.updatedAt,
    ThreadList? threads,
    WorkLog? log,
  }) : threads = threads ?? ThreadList(),
       log = log ?? WorkLog();

  final String id;
  final String name;
  final int imageWidth;
  final int imageHeight;
  final GridCalibration calibration;
  final ChartProgress progress;
  final DateTime updatedAt;
  final ThreadList threads;
  final WorkLog log;

  Project copyWith({
    String? name,
    GridCalibration? calibration,
    ChartProgress? progress,
    DateTime? updatedAt,
    ThreadList? threads,
    WorkLog? log,
  }) => Project(
    id: id,
    name: name ?? this.name,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
    calibration: calibration ?? this.calibration,
    progress: progress ?? this.progress,
    updatedAt: updatedAt ?? this.updatedAt,
    threads: threads ?? this.threads,
    log: log ?? this.log,
  );

  /// Moves the grid, keeping finished cells that still fit on the new size.
  Project recalibrate(GridCalibration next) {
    final old = progress.done;
    if (next.columns == old.columns && next.rows == old.rows) {
      return copyWith(calibration: next);
    }
    final kept = DoneGrid(next.columns, next.rows).mark([
      for (final index in old.changedFrom(DoneGrid(old.columns, old.rows)))
        CellPos(index % old.columns, index ~/ old.columns),
    ]);
    final pin = progress.pin;
    return copyWith(
      calibration: next,
      progress: ChartProgress(
        kept,
        pin: pin != null && kept.contains(pin) ? pin : null,
      ),
    );
  }
}
