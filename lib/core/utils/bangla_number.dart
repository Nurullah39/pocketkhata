/// বাংলা অঙ্ক ও টাকার ফরম্যাটের ইউটিলিটি।
/// টাকা সব জায়গায় পয়সায় পূর্ণসংখ্যা (int) হিসেবে থাকে।
library;

const _banglaDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// সেটিংস থেকে বদলানো যায়: true হলে বাংলা অঙ্ক, false হলে ইংরেজি অঙ্ক।
/// AppSettings লোড হওয়ার সময় ও সেটিংস বদলালে এই মান হালনাগাদ হয়।
bool useBanglaDigits = true;

/// ইংরেজি অঙ্ককে বাংলা অঙ্কে বদলায়। [bangla] না দিলে সেটিংসের মান চলে।
String toBanglaDigits(String input, {bool? bangla}) {
  if (!(bangla ?? useBanglaDigits)) return input;
  return input.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _banglaDigits[int.parse(m.group(0)!)],
  );
}

/// ভারতীয়/বাংলাদেশি ধাঁচে হাজারের ঘরে কমা: ১,২৩,৪৫৬
String _groupThousands(int value) {
  final s = value.abs().toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// পয়সা থেকে "৳১,২৫০" বা পয়সা থাকলে "৳১,২৫০.৫০" আকারে লেখা।
String formatTaka(int poisha, {bool? bangla, bool sign = false}) {
  final negative = poisha < 0;
  final absPoisha = poisha.abs();
  final taka = absPoisha ~/ 100;
  final paisa = absPoisha % 100;
  var text = '৳${_groupThousands(taka)}';
  if (paisa != 0) text += '.${paisa.toString().padLeft(2, '0')}';
  if (negative) {
    text = '-$text';
  } else if (sign) {
    text = '+$text';
  }
  return toBanglaDigits(text, bangla: bangla);
}

/// ব্যবহারকারীর লেখা টাকার অঙ্ক (বাংলা বা ইংরেজি অঙ্ক) পয়সায় বদলায়।
/// ভুল ইনপুটে null।
int? parseTakaToPoisha(String input) {
  var s = input.trim().replaceAll('৳', '').replaceAll(',', '');
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_banglaDigits[i], '$i');
  }
  if (s.isEmpty) return null;
  final value = double.tryParse(s);
  if (value == null || value < 0) return null;
  return (value * 100).round();
}
