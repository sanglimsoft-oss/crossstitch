import 'json.dart';

/// A thread entered by the user.
final class Thread {
  /// Creates a thread; [color] is a `0xRRGGBB` value.
  Thread({
    required this.number,
    this.name = '',
    this.color = 0,
    this.owned = false,
  }) {
    if (number.isEmpty) {
      throw ArgumentError.value(number, 'number', 'is empty');
    }
    RangeError.checkValueInInterval(color, 0, 0xffffff, 'color');
  }

  /// Reads the output of [toJson].
  factory Thread.fromJson(Object? source) {
    final json = asObject(source, 'thread');
    final name = json['name'] ?? '';
    final owned = json['owned'] ?? false;
    final color = json['color'];
    if (name is! String || owned is! bool) {
      throw const FormatException('Invalid thread name or owned flag');
    }
    if (color is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color)) {
      throw FormatException('color must look like #RRGGBB: $color');
    }
    return Thread(
      number: asString(json['number'], 'number'),
      name: name,
      color: int.parse(color.substring(1), radix: 16),
      owned: owned,
    );
  }

  /// Number or code that identifies the thread.
  final String number;

  /// Color name.
  final String name;

  /// Screen color as `0xRRGGBB`.
  final int color;

  /// Whether the user already has it.
  final bool owned;

  /// Returns a copy with the given fields replaced.
  Thread copyWith({String? number, String? name, int? color, bool? owned}) =>
      Thread(
        number: number ?? this.number,
        name: name ?? this.name,
        color: color ?? this.color,
        owned: owned ?? this.owned,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'number': number,
        'name': name,
        'color': '#${color.toRadixString(16).padLeft(6, '0').toUpperCase()}',
        'owned': owned,
      };
}

/// An immutable thread list with unique numbers.
final class ThreadList {
  /// Creates a list; thread numbers must be unique.
  ThreadList([List<Thread> threads = const []])
      : threads = List.unmodifiable(threads) {
    if ({for (final t in threads) t.number}.length != threads.length) {
      throw ArgumentError('Thread numbers must be unique');
    }
  }

  /// Reads the output of [toJson].
  factory ThreadList.fromJson(Object? source) {
    final json = asObject(source, 'thread list');
    checkVersion(json);
    final threads = [
      for (final t in asList(json['threads'], 'threads')) Thread.fromJson(t),
    ];
    return decoded(() => ThreadList(threads));
  }

  /// Threads in insertion order.
  final List<Thread> threads;

  /// Threads still to be bought.
  List<Thread> get missing => [
        for (final t in threads)
          if (!t.owned) t,
      ];

  /// Adds [thread], or replaces the one with the same number in place.
  ThreadList put(Thread thread) {
    final index = threads.indexWhere((t) => t.number == thread.number);
    final next = [...threads];
    if (index < 0) {
      next.add(thread);
    } else {
      next[index] = thread;
    }
    return ThreadList(next);
  }

  /// Returns a list without the thread of that [number].
  ThreadList remove(String number) => ThreadList([
        for (final t in threads)
          if (t.number != number) t,
      ]);

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'threads': [for (final t in threads) t.toJson()],
      };
}
