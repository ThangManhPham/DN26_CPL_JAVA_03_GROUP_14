import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/input/vietnamese_telex.dart';

void main() {
  test('types the planner screenshot sequence', () {
    expect(VietnameseTelex.type('ddi haf noi'), 'đi hà noi');
  });

  test('types common Vietnamese words', () {
    expect(VietnameseTelex.type('ddi'), 'đi');
    expect(VietnameseTelex.type('haf'), 'hà');
    expect(VietnameseTelex.type('nooij'), 'nội');
    expect(VietnameseTelex.type('Tooi'), 'Tôi');
    expect(VietnameseTelex.type('nguowif'), 'người');
    expect(VietnameseTelex.type('chaof'), 'chào');
    expect(VietnameseTelex.type('ddawcj'), 'đặc');
    expect(VietnameseTelex.type('xin chaof'), 'xin chào');
  });

  test('undoes a repeated Telex key', () {
    expect(VietnameseTelex.type('ass'), 'as');
    expect(VietnameseTelex.type('aaa'), 'aa');
    expect(VietnameseTelex.type('ddd'), 'dd');
  });

  test('formatter keeps composing IME text', () {
    const formatter = VietnameseTelexFormatter();
    const composing = TextEditingValue(
      text: 'd',
      selection: TextSelection.collapsed(offset: 1),
      composing: TextRange(start: 0, end: 1),
    );
    expect(
      formatter.formatEditUpdate(TextEditingValue.empty, composing),
      composing,
    );
  });

  test('formatter converts Telex as each key arrives', () {
    const formatter = VietnameseTelexFormatter();
    var value = TextEditingValue.empty;
    for (var i = 0; i < 'ddi haf noi'.length; i++) {
      final key = 'ddi haf noi'.substring(i, i + 1);
      final next = TextEditingValue(
        text: value.text + key,
        selection: TextSelection.collapsed(offset: value.text.length + 1),
      );
      value = formatter.formatEditUpdate(value, next);
    }
    expect(value.text, 'đi hà noi');
  });
}
