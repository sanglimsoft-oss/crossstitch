import 'dart:convert';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:test/test.dart';

void main() {
  WorkSession session(int day, int stitches, [int minutes = 30]) => WorkSession(
        start: DateTime(2026, 3, day, 21),
        duration: Duration(minutes: minutes),
        stitches: stitches,
      );

  test('totals and averages', () {
    final log =
        WorkLog().add(session(1, 100)).add(session(1, 50)).add(session(3, 90));
    expect(log.totalStitches, 240);
    expect(log.totalDuration, const Duration(minutes: 90));
    expect(log.stitchesPerHour, 160);
    expect(log.averagePerActiveDay, 120);
    // March 1 to 4 is four calendar days.
    expect(log.averagePerDay(DateTime(2026, 3, 4, 1)), 60);
    expect(log.averagePerDay(DateTime(2026, 3, 2)), 75);
    expect(log.averagePerDay(DateTime(2026, 2, 28)), isNull);
  });

  test('finish estimate', () {
    final log = WorkLog([session(1, 100), session(2, 100)]);
    final today = DateTime(2026, 3, 2);
    expect(log.estimate(250, today), (days: 3, date: DateTime.utc(2026, 3, 5)));
    expect(log.estimate(200, today)!.days, 2);
    expect(log.estimate(0, today)!.days, 0);
    expect(WorkLog().estimate(10, today), isNull);
    expect(WorkLog([session(1, 0)]).estimate(10, today), isNull);
    expect(() => log.estimate(-1, today), throwsArgumentError);
  });

  test('empty log and invalid sessions', () {
    expect(WorkLog().stitchesPerHour, isNull);
    expect(WorkLog().averagePerActiveDay, isNull);
    expect(() => session(1, -1), throwsArgumentError);
    expect(() => session(1, 1, -1), throwsArgumentError);
  });

  test('JSON round trip and broken input', () {
    final log = WorkLog([session(5, 12)]);
    final json = log.toJson();
    expect(WorkLog.fromJson(jsonDecode(jsonEncode(json))).toJson(), json);
    Map<String, Object?> doc(Map<String, Object?> change) => {
          'version': 1,
          'sessions': [
            <String, Object?>{...log.sessions.first.toJson(), ...change},
          ],
        };
    for (final change in <Map<String, Object?>>[
      {'start': '2026-13-01T00:00:00.000'},
      {'start': 'yesterday'},
      {'seconds': -1},
      {'stitches': 1.5},
    ]) {
      expect(() => WorkLog.fromJson(doc(change)), throwsFormatException,
          reason: '$change');
    }
  });
}
