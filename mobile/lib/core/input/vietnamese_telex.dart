import 'package:flutter/services.dart';

/// UniKey-style Telex so Vietnamese can be typed on the English hardware
/// keyboard the iOS Simulator uses. If the system IME is already composing
/// (on-screen Vietnamese keyboard), the formatter leaves the text alone.
class VietnameseTelex {
  static const _tones = {'s': 1, 'f': 2, 'r': 3, 'x': 4, 'j': 5};

  static const _families = <String, String>{
    'a': 'aáàảãạ',
    'ă': 'ăắằẳẵặ',
    'â': 'âấầẩẫậ',
    'e': 'eéèẻẽẹ',
    'ê': 'êếềểễệ',
    'i': 'iíìỉĩị',
    'o': 'oóòỏõọ',
    'ô': 'ôốồổỗộ',
    'ơ': 'ơớờởỡợ',
    'u': 'uúùủũụ',
    'ư': 'ưứừửữự',
    'y': 'yýỳỷỹỵ',
  };

  static const _circumflex = {
    'a': {'a', 'ă', 'â'},
    'e': {'e', 'ê'},
    'o': {'o', 'ô', 'ơ'},
  };

  static const _hornTo = {'a': 'ă', 'â': 'ă', 'o': 'ơ', 'ô': 'ơ', 'u': 'ư'};

  static const _hornUndo = {'ă': 'a', 'ơ': 'o', 'ư': 'u'};

  static final _info = _buildInfo();

  static Map<String, _Glyph> _buildInfo() {
    final map = <String, _Glyph>{};
    _families.forEach((family, letters) {
      final chars = _chars(letters);
      for (var tone = 0; tone < chars.length; tone++) {
        final lower = chars[tone];
        map[lower] = _Glyph(family, tone, false);
        map[lower.toUpperCase()] = _Glyph(family, tone, true);
      }
    });
    return map;
  }

  static List<String> _chars(String value) => [
    for (final rune in value.runes) String.fromCharCode(rune),
  ];

  static String type(String keys) {
    var text = '';
    for (final key in _chars(keys)) {
      if (_isLetter(key)) {
        final match = RegExp(r'\p{L}*$', unicode: true).firstMatch(text);
        final word = match?[0] ?? '';
        text = text.substring(0, text.length - word.length) + apply(word, key);
      } else {
        text += key;
      }
    }
    return text;
  }

  static String apply(String word, String key) {
    if (key.isEmpty) return word;
    final lower = key.toLowerCase();
    if (lower == 'd') {
      final changed = _applyD(word, key);
      if (changed != null) return changed;
    }
    if (_circumflex.containsKey(lower)) {
      final changed = _applyCircumflex(word, lower, key);
      if (changed != null) return changed;
    }
    if (lower == 'w') {
      final changed = _applyW(word, key);
      if (changed != null) return changed;
    }
    final tone = _tones[lower];
    if (tone != null) {
      final changed = _applyTone(word, tone, key);
      if (changed != null) return changed;
    }
    return word + key;
  }

  static String? _applyD(String word, String key) {
    if (word.isEmpty) return null;
    final chars = _chars(word);
    final last = chars.last;
    final lower = last.toLowerCase();
    if (lower == 'd') {
      chars[chars.length - 1] = last == last.toUpperCase() ? 'Đ' : 'đ';
      return chars.join();
    }
    if (lower == 'đ') {
      chars[chars.length - 1] = last == last.toUpperCase() ? 'D' : 'd';
      return chars.join() + key;
    }
    return null;
  }

  static String? _applyCircumflex(String word, String key, String raw) {
    final chars = _chars(word);
    final allowed = _circumflex[key]!;
    final target = switch (key) {
      'a' => 'â',
      'e' => 'ê',
      'o' => 'ô',
      _ => key,
    };
    for (var i = chars.length - 1; i >= 0; i--) {
      final glyph = _info[chars[i]];
      if (glyph == null || !allowed.contains(glyph.family)) continue;
      if (glyph.family == target) {
        chars[i] = _letter(key, glyph.tone, glyph.upper);
        return chars.join() + raw;
      }
      chars[i] = _letter(target, glyph.tone, glyph.upper);
      return chars.join();
    }
    return null;
  }

  static String? _applyW(String word, String raw) {
    if (word.isEmpty) return raw == 'W' ? 'Ư' : 'ư';
    final chars = _chars(word);
    if (chars.length >= 2) {
      final a = _info[chars[chars.length - 2]];
      final b = _info[chars[chars.length - 1]];
      if (a != null &&
          b != null &&
          a.family == 'u' &&
          (b.family == 'o' || b.family == 'ô')) {
        final tone = b.tone != 0 ? b.tone : a.tone;
        chars[chars.length - 2] = _letter('ư', 0, a.upper);
        chars[chars.length - 1] = _letter('ơ', tone, b.upper);
        return chars.join();
      }
    }
    for (var i = chars.length - 1; i >= 0; i--) {
      final glyph = _info[chars[i]];
      if (glyph == null) continue;
      if (_hornTo.containsKey(glyph.family)) {
        chars[i] = _letter(_hornTo[glyph.family]!, glyph.tone, glyph.upper);
        return chars.join();
      }
      if (_hornUndo.containsKey(glyph.family)) {
        chars[i] = _letter(_hornUndo[glyph.family]!, glyph.tone, glyph.upper);
        return chars.join() + raw;
      }
      break;
    }
    return word + (raw == 'W' ? 'Ư' : 'ư');
  }

  static String? _applyTone(String word, int tone, String raw) {
    final chars = _chars(word);
    final index = _toneIndex(chars);
    if (index == null) return null;
    final glyph = _info[chars[index]];
    if (glyph == null) return null;
    if (glyph.tone == tone) {
      chars[index] = _letter(glyph.family, 0, glyph.upper);
      return chars.join() + raw;
    }
    chars[index] = _letter(glyph.family, tone, glyph.upper);
    return chars.join();
  }

  static int? _toneIndex(List<String> chars) {
    final vowels = <int>[];
    for (var i = 0; i < chars.length; i++) {
      if (_info.containsKey(chars[i])) vowels.add(i);
    }
    if (vowels.isEmpty) return null;
    int? marked;
    int? hornU;
    for (final i in vowels) {
      final family = _info[chars[i]]!.family;
      if (const {'ă', 'â', 'ê', 'ô', 'ơ'}.contains(family)) marked = i;
      if (family == 'ư') hornU = i;
    }
    if (marked != null) return marked;
    if (hornU != null) return hornU;
    if (vowels.length == 1) return vowels.first;
    final last = vowels.last;
    final prev = vowels[vowels.length - 2];
    final pair =
        '${_bare(_info[chars[prev]]!.family)}${_bare(_info[chars[last]]!.family)}';
    final coda = chars.skip(last + 1).join();
    if (const {'oa', 'oe', 'uy'}.contains(pair)) return last;
    if (coda.isEmpty &&
        const {
          'ai',
          'ao',
          'au',
          'ay',
          'eo',
          'eu',
          'ia',
          'iu',
          'ie',
          'oi',
          'ua',
          'ue',
          'ui',
          'uu',
        }.contains(pair)) {
      return prev;
    }
    return last;
  }

  static String _bare(String family) => switch (family) {
    'ă' || 'â' => 'a',
    'ê' => 'e',
    'ô' || 'ơ' => 'o',
    'ư' => 'u',
    _ => family,
  };

  static String _letter(String family, int tone, bool upper) {
    final letters = _chars(_families[family]!);
    final letter = letters[tone.clamp(0, letters.length - 1)];
    return upper ? letter.toUpperCase() : letter;
  }

  static bool _isLetter(String key) =>
      RegExp(r'^\p{L}$', unicode: true).hasMatch(key);
}

class _Glyph {
  const _Glyph(this.family, this.tone, this.upper);
  final String family;
  final int tone;
  final bool upper;
}

class VietnameseTelexFormatter extends TextInputFormatter {
  const VietnameseTelexFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }
    if (!newValue.selection.isCollapsed) return newValue;
    if (newValue.text.length != oldValue.text.length + 1) return newValue;
    final cursor = newValue.selection.baseOffset;
    if (cursor < 1) return newValue;
    final inserted = newValue.text.substring(cursor - 1, cursor);
    if (!RegExp(r'^\p{L}$', unicode: true).hasMatch(inserted)) return newValue;
    final before = newValue.text.substring(0, cursor - 1);
    final after = newValue.text.substring(cursor);
    final match = RegExp(r'\p{L}*$', unicode: true).firstMatch(before);
    final word = match?[0] ?? '';
    final prefix = before.substring(0, before.length - word.length);
    final next = VietnameseTelex.apply(word, inserted);
    return TextEditingValue(
      text: prefix + next + after,
      selection: TextSelection.collapsed(offset: prefix.length + next.length),
    );
  }
}
