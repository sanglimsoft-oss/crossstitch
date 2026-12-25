import 'json.dart';

/// A width and height in one unit.
typedef Size2 = ({double width, double height});

const _cmPerInch = 2.54;

/// The weave of a piece of fabric.
final class Fabric {
  /// Creates a fabric.
  ///
  /// [count] is threads (or Aida squares) per inch and [threadsPerStitch] is 1
  /// for Aida and usually 2 for evenweave and linen.
  Fabric(this.count, {this.threadsPerStitch = 1}) {
    RangeError.checkValueInInterval(count, 1, 100, 'count');
    RangeError.checkValueInInterval(
        threadsPerStitch, 1, 10, 'threadsPerStitch');
  }

  /// Reads the output of [toJson].
  factory Fabric.fromJson(Object? source) {
    final json = asObject(source, 'fabric');
    checkVersion(json);
    return Fabric(
      asInt(json['count'], 'count', min: 1, max: 100),
      threadsPerStitch:
          asInt(json['threadsPerStitch'], 'threadsPerStitch', min: 1, max: 10),
    );
  }

  /// Threads per inch.
  final int count;

  /// Threads covered by one stitch in each direction.
  final int threadsPerStitch;

  /// Stitches per inch.
  double get stitchesPerInch => count / threadsPerStitch;

  /// Returns a copy with the given fields replaced.
  Fabric copyWith({int? count, int? threadsPerStitch}) => Fabric(
        count ?? this.count,
        threadsPerStitch: threadsPerStitch ?? this.threadsPerStitch,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'count': count,
        'threadsPerStitch': threadsPerStitch,
      };

  /// Size of the stitched design in inches.
  Size2 designInches(int columns, int rows) {
    if (columns < 1 || rows < 1) {
      throw ArgumentError('A design needs at least one column and row');
    }
    return (
      width: columns / stitchesPerInch,
      height: rows / stitchesPerInch,
    );
  }

  /// Size of the stitched design in centimetres.
  Size2 designCm(int columns, int rows) {
    final size = designInches(columns, rows);
    return (
      width: size.width * _cmPerInch,
      height: size.height * _cmPerInch,
    );
  }

  /// Fabric to cut in inches, with [marginInches] added on every side.
  Size2 cutInches(int columns, int rows, {double marginInches = 3}) {
    if (!(marginInches >= 0 && marginInches.isFinite)) {
      throw ArgumentError.value(
          marginInches, 'marginInches', 'must not be negative');
    }
    final size = designInches(columns, rows);
    return (
      width: size.width + 2 * marginInches,
      height: size.height + 2 * marginInches,
    );
  }

  /// [cutInches] converted to centimetres.
  Size2 cutCm(int columns, int rows, {double marginInches = 3}) {
    final size = cutInches(columns, rows, marginInches: marginInches);
    return (
      width: size.width * _cmPerInch,
      height: size.height * _cmPerInch,
    );
  }
}
