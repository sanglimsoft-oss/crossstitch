import 'json.dart';

/// One stretch of stitching.
final class WorkSession {
  /// Creates a session; [duration] and [stitches] must not be negative.
  WorkSession({
    required this.start,
    required this.duration,
    required this.stitches,
  }) {
    if (duration.isNegative || stitches < 0) {
      throw ArgumentError('Duration and stitches must not be negative');
    }
  }

  /// Reads the output of [toJson].
  factory WorkSession.fromJson(Object? source) {
    final json = asObject(source, 'session');
    final text = asString(json['start'], 'start');
    final start = DateTime.tryParse(text);
    // DateTime rolls over values such as month 13 instead of rejecting them.
    if (start == null || start.toIso8601String() != text) {
      throw FormatException('start is not an ISO 8601 time: $text');
    }
    return WorkSession(
      start: start,
      duration: Duration(
          seconds: asInt(json['seconds'], 'seconds', min: 0, max: 1 << 31)),
      stitches: asInt(json['stitches'], 'stitches', min: 0, max: 1 << 31),
    );
  }

  /// When the session began, in the caller's time zone.
  final DateTime start;

  /// Time spent stitching.
  final Duration duration;

  /// Stitches finished in the session.
  final int stitches;

  /// Returns a copy with the given fields replaced.
  WorkSession copyWith({DateTime? start, Duration? duration, int? stitches}) =>
      WorkSession(
        start: start ?? this.start,
        duration: duration ?? this.duration,
        stitches: stitches ?? this.stitches,
      );

  /// JSON form; the duration is kept in whole seconds.
  Map<String, Object?> toJson() => {
        'start': start.toIso8601String(),
        'seconds': duration.inSeconds,
        'stitches': stitches,
      };
}

/// Days still needed and the date the chart would be finished.
typedef FinishEstimate = ({int days, DateTime date});

// UTC midnight of the calendar date, so daylight saving cannot shift counts.
DateTime _day(DateTime time) => DateTime.utc(time.year, time.month, time.day);

/// An immutable list of sessions.
final class WorkLog {
  /// Creates a log.
  WorkLog([List<WorkSession> sessions = const []])
      : sessions = List.unmodifiable(sessions);

  /// Reads the output of [toJson].
  factory WorkLog.fromJson(Object? source) {
    final json = asObject(source, 'work log');
    checkVersion(json);
    return WorkLog([
      for (final s in asList(json['sessions'], 'sessions'))
        WorkSession.fromJson(s),
    ]);
  }

  /// Sessions in the order they were added.
  final List<WorkSession> sessions;

  /// Returns a log with [session] appended.
  WorkLog add(WorkSession session) => WorkLog([...sessions, session]);

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'sessions': [for (final s in sessions) s.toJson()],
      };

  /// Time spent over all sessions.
  Duration get totalDuration =>
      sessions.fold(Duration.zero, (sum, s) => sum + s.duration);

  /// Stitches over all sessions.
  int get totalStitches => sessions.fold(0, (sum, s) => sum + s.stitches);

  /// Stitches per hour, or `null` with no recorded time.
  double? get stitchesPerHour {
    final seconds = totalDuration.inSeconds;
    return seconds == 0 ? null : totalStitches * 3600 / seconds;
  }

  /// Average over days that have a session, or `null` for an empty log.
  double? get averagePerActiveDay {
    if (sessions.isEmpty) return null;
    final days = {for (final s in sessions) _day(s.start)};
    return totalStitches / days.length;
  }

  /// Average over calendar days from the first session through [today].
  ///
  /// Rest days count. Sessions dated after [today] are left out; returns
  /// `null` if none remain.
  double? averagePerDay(DateTime today) {
    final end = _day(today);
    DateTime? first;
    var stitches = 0;
    for (final session in sessions) {
      final day = _day(session.start);
      if (day.isAfter(end)) continue;
      if (first == null || day.isBefore(first)) first = day;
      stitches += session.stitches;
    }
    if (first == null) return null;
    return stitches / (end.difference(first).inDays + 1);
  }

  /// Projects the finish from [averagePerDay]; `null` if there is no pace.
  ///
  /// The returned date is at UTC midnight of the calendar day.
  FinishEstimate? estimate(int remaining, DateTime today) {
    if (remaining < 0) {
      throw ArgumentError.value(remaining, 'remaining', 'must not be negative');
    }
    if (remaining == 0) return (days: 0, date: _day(today));
    final pace = averagePerDay(today);
    if (pace == null || pace == 0) return null;
    final days = (remaining / pace - 1e-9).ceil();
    return (days: days, date: _day(today).add(Duration(days: days)));
  }
}
