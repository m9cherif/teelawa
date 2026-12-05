import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../core/arabic.dart';
import '../core/constants.dart';
import 'models.dart';

class QuranRepository {
  final List<SurahInfo> surahs = [];
  final List<QuranWord> words = [];
  final List<HizbQuarter> quarters = [];
  final Map<int, List<QuranWord>> _pageWords = {};
  final Map<String, Ayah> _ayahs = {};
  final Map<int, List<int>> _surahAyahNumbers = {};
  final Map<int, PageTimeline?> _timelineCache = {};
  final Map<int, QuranWord> _wordById = {};
  late List<String> _normalizedWords;
  late PageManifest manifest;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;

    final surahRaw =
        jsonDecode(await rootBundle.loadString('assets/data/surah_index.json'))
            as List<dynamic>;
    final metaRaw =
        jsonDecode(await rootBundle.loadString('assets/data/surahs_meta.json'))
            as List<dynamic>;
    final metaByNumber = <int, Map<String, dynamic>>{
      for (final item in metaRaw)
        (item as Map<String, dynamic>)['n'] as int: item,
    };

    for (final item in surahRaw) {
      final row = item as Map<String, dynamic>;
      final number = (row['num_soura'] as num).toInt();
      final meta = metaByNumber[number];
      surahs.add(
        SurahInfo(
          number: number,
          arabicName: cleanSurahName(row['soura'] as String),
          englishName: (meta?['en'] as String?) ?? 'Surah $number',
          translation: (meta?['tr'] as String?) ?? '',
          revelationType: (meta?['type'] as String?) ?? 'Meccan',
          ayahCount: (row['nbr_aya'] as num).toInt(),
          startPage: (row['num_page'] as num).toInt(),
        ),
      );
    }
    surahs.sort((a, b) => a.number.compareTo(b.number));

    final wordRaw =
        jsonDecode(await rootBundle.loadString('assets/data/word_index.json'))
            as List<dynamic>;
    for (var i = 0; i < wordRaw.length; i++) {
      final row = wordRaw[i] as List<dynamic>;
      final word = QuranWord(
        id: i + 1,
        text: row[0] as String,
        surah: (row[1] as num).toInt(),
        ayah: (row[2] as num).toInt(),
        page: (row[3] as num).toInt(),
      );
      words.add(word);
      _wordById[word.id] = word;
      _pageWords.putIfAbsent(word.page, () => []).add(word);
      final key = '${word.surah}:${word.ayah}';
      _ayahs
          .putIfAbsent(
            key,
            () => Ayah(surah: word.surah, number: word.ayah, words: []),
          )
          .words
          .add(word);
      _surahAyahNumbers.putIfAbsent(word.surah, () => []).add(word.ayah);
    }

    for (final entry in _surahAyahNumbers.entries) {
      final unique = entry.value.toSet().toList()..sort();
      _surahAyahNumbers[entry.key] = unique;
    }

    _normalizedWords = [for (final w in words) normalizeArabic(w.text)];

    final quarterRaw = jsonDecode(
      await rootBundle.loadString('assets/data/hizb_quarters.json'),
    ) as List<dynamic>;
    for (final item in quarterRaw) {
      final row = item as Map<String, dynamic>;
      quarters.add(
        HizbQuarter(
          hizb: (row['hizb'] as num).toInt(),
          quarter: (row['quarter'] as num).toInt(),
          rub: (row['rub'] as num).toInt(),
          page: (row['page'] as num).toInt(),
        ),
      );
    }
    quarters.sort((a, b) => a.page.compareTo(b.page));

    manifest = PageManifest.fromJson(
      jsonDecode(
            await rootBundle.loadString('assets/data/page_manifest.json'),
          )
          as Map<String, dynamic>,
    );

    _loaded = true;
  }

  SurahInfo surah(int number) => surahs[number - 1];

  Ayah? ayah(int surahNumber, int ayahNumber) =>
      _ayahs['$surahNumber:$ayahNumber'];

  List<Ayah> ayahsOfSurah(int surahNumber, {bool includeBasmala = true}) {
    final numbers = _surahAyahNumbers[surahNumber] ?? const [];
    return [
      for (final n in numbers)
        if (includeBasmala || n != 0) _ayahs['$surahNumber:$n']!,
    ];
  }

  QuranWord? wordById(int id) => _wordById[id];

  List<QuranWord> wordsOfPage(int page) => _pageWords[page] ?? const [];

  List<Ayah> ayahsOfPage(int page) {
    final pageWords = _pageWords[page];
    if (pageWords == null || pageWords.isEmpty) return const [];
    final grouped = <String, List<QuranWord>>{};
    final order = <String>[];
    for (final word in pageWords) {
      final key = '${word.surah}:${word.ayah}';
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
        order.add(key);
      }
      grouped[key]!.add(word);
    }
    return [
      for (final key in order)
        Ayah(
          surah: grouped[key]!.first.surah,
          number: grouped[key]!.first.ayah,
          words: grouped[key]!,
        ),
    ];
  }

  int pageOfAyah(int surahNumber, int ayahNumber) {
    final found = _ayahs['$surahNumber:$ayahNumber'];
    if (found != null) return found.page;
    if (surahNumber >= 1 && surahNumber <= surahs.length) {
      return surahs[surahNumber - 1].startPage;
    }
    return 1;
  }

  int pageOfSurah(int surahNumber) =>
      surahNumber >= 1 && surahNumber <= surahs.length
          ? surahs[surahNumber - 1].startPage
          : 1;

  int juzOfPage(int page) => ((page - 1) ~/ 20 + 1).clamp(1, 30);

  HizbQuarter? quarterOfPage(int page) {
    HizbQuarter? found;
    for (final quarter in quarters) {
      if (quarter.page <= page) {
        found = quarter;
      } else {
        break;
      }
    }
    return found;
  }

  Future<PageTimeline?> timelineFor(int page) async {
    if (_timelineCache.containsKey(page)) return _timelineCache[page];
    if (!manifest.hasTimeline(page)) {
      _timelineCache[page] = null;
      return null;
    }
    try {
      final raw = await rootBundle
          .loadString('assets/timelines/${AppConstants.page3(page)}.json');
      final timeline =
          PageTimeline.fromJson(page, jsonDecode(raw) as Map<String, dynamic>);
      _timelineCache[page] = timeline;
      return timeline;
    } catch (_) {
      _timelineCache[page] = null;
      return null;
    }
  }

  List<SearchHit> search(String query, {int limit = 60}) {
    final tokens = tokenizeArabic(query);
    if (tokens.isEmpty) return const [];

    final found = <String, List<QuranWord>>{};
    final maxKeys = limit * 4;

    if (tokens.length == 1) {
      final token = tokens.first;
      for (var i = 0; i < words.length; i++) {
        if (_normalizedWords[i].contains(token)) {
          final word = words[i];
          found.putIfAbsent('${word.surah}:${word.ayah}', () => []).add(word);
          if (found.length >= maxKeys) break;
        }
      }
    } else {
      for (var i = 0; i + tokens.length <= words.length; i++) {
        var matches = true;
        for (var k = 0; k < tokens.length; k++) {
          if (!_normalizedWords[i + k].contains(tokens[k])) {
            matches = false;
            break;
          }
        }
        if (matches) {
          final word = words[i];
          found.putIfAbsent('${word.surah}:${word.ayah}', () => []).add(word);
          if (found.length >= maxKeys) break;
        }
      }
    }

    final hits = <SearchHit>[];
    for (final entry in found.entries) {
      final ayah = _ayahs[entry.key];
      if (ayah == null) continue;
      hits.add(SearchHit(ayah: ayah, words: entry.value));
      if (hits.length >= limit) break;
    }
    return hits;
  }
}
