/// Arabic text helpers: normalization, tokenization and recitation diffing.
library;

final RegExp _diacritics = RegExp(
  r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
);
final RegExp _nonArabic = RegExp(r'[^\u0600-\u06FF\s]');
final RegExp _spaces = RegExp(r'\s+');

const Map<String, String> _letterMap = {
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ى': 'ي',
  'ة': 'ه',
  'ؤ': 'و',
  'ئ': 'ي',
};

/// Removes diacritics/tatweel and unifies common letter variants so that
/// recitation output can be compared with the Uthmani text.
String normalizeArabic(String input) {
  var text = input.replaceAll(_diacritics, '');
  _letterMap.forEach((from, to) {
    text = text.replaceAll(from, to);
  });
  text = text.replaceAll(_nonArabic, ' ');
  text = text.replaceAll(_spaces, ' ').trim();
  return text;
}

List<String> tokenizeArabic(String input) {
  final normalized = normalizeArabic(input);
  if (normalized.isEmpty) return const [];
  return normalized.split(' ').where((w) => w.isNotEmpty).toList();
}

/// Removes the "سُورَةُ" prefix and diacritics for a clean display name.
String cleanSurahName(String raw) {
  var name = raw.replaceAll(RegExp(r'^سُورَةُ\s*'), '').trim();
  name = name.replaceAll(_diacritics, '');
  return name;
}

class RecitationDiff {
  RecitationDiff({
    required this.expected,
    required this.heard,
    required this.matched,
  });

  final List<String> expected;
  final List<String> heard;

  /// One flag per expected word.
  final List<bool> matched;

  int get total => expected.length;
  int get correct => matched.where((m) => m).length;
  double get score => total == 0 ? 0 : correct / total;

  List<String> get missed => [
        for (var i = 0; i < expected.length; i++)
          if (!matched[i]) expected[i],
      ];

  String get grade {
    final s = score;
    if (total == 0) return '—';
    if (s >= 0.98) return 'ممتاز';
    if (s >= 0.9) return 'جيد جدًا';
    if (s >= 0.75) return 'جيد';
    if (s >= 0.5) return 'مقبول';
    return 'أعد المحاولة';
  }
}

/// Aligns the expected ayah words with the transcript using a longest common
/// subsequence so that insertions/deletions do not shift the whole result.
RecitationDiff alignRecitation(List<String> expected, List<String> heard) {
  final n = expected.length;
  final m = heard.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      if (expected[i] == heard[j]) {
        dp[i][j] = dp[i + 1][j + 1] + 1;
      } else {
        dp[i][j] = dp[i + 1][j] > dp[i][j + 1]
            ? dp[i + 1][j]
            : dp[i][j + 1];
      }
    }
  }

  final matched = List<bool>.filled(n, false);
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (expected[i] == heard[j]) {
      matched[i] = true;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return RecitationDiff(expected: expected, heard: heard, matched: matched);
}

/// Normalizes a page-local word list into a single searchable string.
String joinWords(Iterable<String> words) => words.join(' ');

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

/// Converts Western digits in [value] to Arabic-Indic digits.
String arabicDigits(Object value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_arabicDigits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}
