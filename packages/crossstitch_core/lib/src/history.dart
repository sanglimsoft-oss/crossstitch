import 'done_grid.dart';

/// The result of an undo or redo: the new history and the restored chart.
typedef HistoryStep = ({History history, DoneGrid grid});

/// Immutable undo and redo stacks storing only flipped cells.
final class History {
  /// Creates an empty history keeping at most [limit] steps.
  History({this.limit = 50})
      : _done = const [],
        _undone = const [] {
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'must be positive');
    }
  }

  History._(this.limit, this._done, this._undone);

  /// Maximum number of undoable steps.
  final int limit;

  final List<List<int>> _done;
  final List<List<int>> _undone;

  /// Steps available to [undo].
  int get undoCount => _done.length;

  /// Steps available to [redo].
  int get redoCount => _undone.length;

  /// Adds one step; record a whole drag as a single step.
  ///
  /// Unchanged charts are ignored. A new step discards the redo stack.
  History record(DoneGrid before, DoneGrid after) {
    final changed = after.changedFrom(before);
    if (changed.isEmpty) return this;
    final done = [..._done, changed];
    if (done.length > limit) done.removeAt(0);
    return History._(limit, done, const []);
  }

  /// Reverts the latest step of [grid], or returns `null` if there is none.
  HistoryStep? undo(DoneGrid grid) {
    if (_done.isEmpty) return null;
    return (
      history: History._(
          limit, _done.sublist(0, _done.length - 1), [..._undone, _done.last]),
      grid: grid.flip(_done.last),
    );
  }

  /// Reapplies the latest undone step, or returns `null` if there is none.
  HistoryStep? redo(DoneGrid grid) {
    if (_undone.isEmpty) return null;
    return (
      history: History._(limit, [..._done, _undone.last],
          _undone.sublist(0, _undone.length - 1)),
      grid: grid.flip(_undone.last),
    );
  }
}
