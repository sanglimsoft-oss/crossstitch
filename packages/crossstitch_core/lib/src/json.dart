/// Decodes a JSON object, rejecting any other shape.
Map<String, Object?> asObject(Object? value, String what) {
  if (value is Map<String, Object?>) return value;
  throw FormatException('$what must be an object');
}

/// Reads a JSON array.
List<Object?> asList(Object? value, String what) {
  if (value is List<Object?>) return value;
  throw FormatException('$what must be an array');
}

/// Reads an integer within `min..max`.
int asInt(Object? value, String what, {required int min, required int max}) {
  if (value is int && value >= min && value <= max) return value;
  throw FormatException('$what must be an integer from $min to $max');
}

/// Reads a finite number.
double asNumber(Object? value, String what) {
  if (value is num && value.isFinite) return value.toDouble();
  throw FormatException('$what must be a number');
}

/// Reads a non-empty string.
String asString(Object? value, String what) {
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('$what must be a non-empty string');
}

/// Rejects documents written in a format other than version 1.
void checkVersion(Map<String, Object?> json) {
  if (json['version'] != 1) {
    throw FormatException('Unsupported version: ${json['version']}');
  }
}

/// Runs a constructor on decoded data, reporting bad values as bad input.
T decoded<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (error) {
    throw FormatException('Invalid value: ${error.message}');
  }
}
