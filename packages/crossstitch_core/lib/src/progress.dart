import 'cells.dart';
import 'done_grid.dart';
import 'json.dart';

/// Finished and total stitches of some part of a chart.
final class Tally {
  /// Creates a tally.
  const Tally(this.done, this.total);

  /// Finished stitches.
  final int done;

  /// All stitches.
  final int total;

  /// Stitches left.
  int get remaining => total - done;

  /// Completion from 0 to 100.
  double get percent => total == 0 ? 0 : done * 100 / total;

  /// Whether nothing is left.
  bool get isComplete => done == total;

  @override
  bool operator ==(Object other) =>
      other is Tally && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);

  @override
  String toString() => '$done/$total';
}

/// One square section of a chart; edge sections may be smaller.
typedef BlockTally = ({int column, int row, Tally tally});

/// The order in which [ChartProgress.nextCell] walks a chart.
enum StitchOrder {
  /// Row by row across the whole chart.
  rows,

  /// Section by section, each one row by row.
  blocks,
}

/// Finished stitches together with the "up to here" pin.
final class ChartProgress {
  /// Creates progress; a pin must lie on the chart.
  ChartProgress(this.done, {this.pin}) {
    final mark = pin;
    if (mark != null && !done.contains(mark)) {
      throw ArgumentError.value(mark, 'pin', 'is outside the chart');
    }
  }

  /// Reads the output of [toJson].
  factory ChartProgress.fromJson(Object? source) {
    final json = asObject(source, 'progress');
    checkVersion(json);
    final done = DoneGrid.fromJson(json['done']);
    final pin = json['pin'] == null ? null : CellPos.fromJson(json['pin']);
    return decoded(() => ChartProgress(done, pin: pin));
  }

  /// Side of a section in stitches.
  static const blockSize = 10;

  /// Finished stitches.
  final DoneGrid done;

  /// Where the stitcher stopped, if marked.
  final CellPos? pin;

  /// Returns a copy; [clearPin] removes the pin.
  ChartProgress copyWith(
          {DoneGrid? done, CellPos? pin, bool clearPin = false}) =>
      ChartProgress(done ?? this.done, pin: clearPin ? null : pin ?? this.pin);

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'done': done.toJson(),
        if (pin != null) 'pin': pin!.toJson(),
      };

  /// Progress of the whole chart.
  Tally get overall => Tally(done.doneCount, done.total);

  Tally _area(int left, int top, int width, int height) {
    var count = 0, total = 0;
    for (var row = top; row < top + height && row < done.rows; row++) {
      for (var c = left; c < left + width && c < done.columns; c++) {
        total++;
        if (done.isDone(CellPos(c, row))) count++;
      }
    }
    return Tally(count, total);
  }

  /// Progress of every 10 by 10 section, row by row.
  List<BlockTally> blocks() => [
        for (var row = 0; row * blockSize < done.rows; row++)
          for (var column = 0; column * blockSize < done.columns; column++)
            (
              column: column,
              row: row,
              tally: _area(
                  column * blockSize, row * blockSize, blockSize, blockSize),
            ),
      ];

  /// Progress of one row.
  Tally rowTally(int row) {
    RangeError.checkValueInInterval(row, 0, done.rows - 1, 'row');
    return _area(0, row, done.columns, 1);
  }

  /// The pinned row, else the first unfinished row, or `null` when complete.
  int? get currentRow {
    final mark = pin;
    if (mark != null) return mark.row;
    for (var row = 0; row < done.rows; row++) {
      if (!rowTally(row).isComplete) return row;
    }
    return null;
  }

  /// The first unfinished cell after the pin, wrapping around to the start.
  ///
  /// Without a pin the search starts at the top left. Returns `null` when the
  /// chart is complete.
  CellPos? nextCell({StitchOrder order = StitchOrder.rows}) {
    if (overall.isComplete) return null;
    var passedPin = pin == null;
    CellPos? beforePin;
    for (final cell in _walk(order)) {
      if (!done.isDone(cell)) {
        if (passedPin) return cell;
        beforePin ??= cell;
      }
      if (cell == pin) passedPin = true;
    }
    return beforePin;
  }

  Iterable<CellPos> _walk(StitchOrder order) sync* {
    final width = order == StitchOrder.rows ? done.columns : blockSize;
    final height = order == StitchOrder.rows ? done.rows : blockSize;
    for (var top = 0; top < done.rows; top += height) {
      for (var left = 0; left < done.columns; left += width) {
        for (var row = top; row < top + height && row < done.rows; row++) {
          for (var c = left; c < left + width && c < done.columns; c++) {
            yield CellPos(c, row);
          }
        }
      }
    }
  }
}
