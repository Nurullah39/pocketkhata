import 'package:flutter_test/flutter_test.dart';
import 'package:pocketkhata/core/utils/bangla_number.dart';

void main() {
  test('বাংলা অঙ্ক রূপান্তর', () {
    expect(toBanglaDigits('0123456789'), '০১২৩৪৫৬৭৮৯');
    expect(toBanglaDigits('123', bangla: false), '123');
  });

  test('টাকার ফরম্যাট', () {
    expect(formatTaka(125000), '৳১,২৫০');
    expect(formatTaka(123456700), '৳১২,৩৪,৫৬৭');
    expect(formatTaka(125050), '৳১,২৫০.৫০');
    expect(formatTaka(-50000), '-৳৫০০');
  });

  test('টাকার ইনপুট পার্স', () {
    expect(parseTakaToPoisha('১২৫০'), 125000);
    expect(parseTakaToPoisha('1,250.50'), 125050);
    expect(parseTakaToPoisha('ভুল'), isNull);
  });
}
