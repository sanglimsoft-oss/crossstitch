import 'dart:convert';

import 'package:crossstitch_core/crossstitch_core.dart';
import 'package:test/test.dart';

void main() {
  test('thread list add, replace and remove', () {
    var list = ThreadList()
        .put(Thread(number: '1', name: 'Red', color: 0xff0000))
        .put(Thread(number: '2'));
    list = list.put(list.threads.first.copyWith(owned: true));
    expect(list.threads.map((t) => t.number), ['1', '2']);
    expect(list.missing.single.number, '2');
    expect(list.remove('1').threads, hasLength(1));
    final json = list.toJson();
    expect((json['threads']! as List<Object?>).first, {
      'number': '1',
      'name': 'Red',
      'color': '#FF0000',
      'owned': true,
    });
    expect(ThreadList.fromJson(jsonDecode(jsonEncode(json))).toJson(), json);
  });

  test('invalid threads', () {
    expect(() => Thread(number: ''), throwsArgumentError);
    expect(() => Thread(number: '1', color: 0x1000000), throwsRangeError);
    expect(() => ThreadList([Thread(number: '1'), Thread(number: '1')]),
        throwsArgumentError);
    final one = Thread(number: '1').toJson();
    for (final threads in [
      <Object?>[one, one],
      <Object?>[
        <String, Object?>{...one, 'color': 'red'},
      ],
      <Object?>[
        <String, Object?>{...one, 'number': ''},
      ],
    ]) {
      expect(
          () => ThreadList.fromJson(
              <String, Object?>{'version': 1, 'threads': threads}),
          throwsFormatException);
    }
  });

  test('fabric sizes', () {
    // 140 x 70 stitches on 14 count are 10 x 5 inches.
    final aida = Fabric(14);
    expect(aida.designInches(140, 70), (width: 10.0, height: 5.0));
    expect(aida.designCm(140, 70).width, closeTo(25.4, 1e-9));
    expect(aida.cutInches(140, 70), (width: 16.0, height: 11.0));
    expect(aida.cutCm(140, 70, marginInches: 0).height, closeTo(12.7, 1e-9));
    final linen = Fabric(28, threadsPerStitch: 2);
    expect(linen.designInches(140, 70), (width: 10.0, height: 5.0));
    expect(Fabric.fromJson(linen.toJson()).toJson(), linen.toJson());
    expect(() => Fabric(0), throwsArgumentError);
    expect(() => aida.designInches(0, 1), throwsArgumentError);
    expect(() => aida.cutInches(1, 1, marginInches: -1), throwsArgumentError);
    expect(() => Fabric.fromJson(<String, Object?>{'version': 1, 'count': 0}),
        throwsFormatException);
  });
}
