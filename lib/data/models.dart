import 'dart:convert';

class QuranWord {
  const QuranWord({
    required this.id,
    required this.text,
    required this.surah,
    required this.ayah,
    required this.page,
  });

  final int id;
  final String text;
  final int surah;
  final int ayah;
  final int page;
}

class Ayah {
  Ayah({required this.surah, required this.number, required this.words});

  final int surah;
  final int number;
  final List<QuranWord> words;

  String get text => words.map((w) => w.text).join(' ');
  int get page => words.isEmpty ? 1 : words.first.page;
  String get key => '$surah:$number';
  bool get isBasmala => number == 0;

  /// Ayah number as shown to the user (basmala is not numbered).
  String get label {
    if (isBasmala) return '';
    return '$number';
  }
}

class SurahInfo {
  const SurahInfo({
    required this.number,
    required this.arabicName,
    required this.englishName,
    required this.translation,
    required this.revelationType,
    required this.ayahCount,
    required this.startPage,
  });

  final int number;
  final String arabicName;
  final String englishName;
  final String translation;
  final String revelationType;

  /// Count as stored in the data (basmala included for most surahs).
  final int ayahCount;
  final int startPage;

  /// Number of numbered ayahs (excluding the un-numbered basmala).
  int get numberedAyahCount {
    if (number == 1 || number == 9) return ayahCount;
    return ayahCount - 1;
  }

  /// Surah 2..114 (except 9) carry an un-numbered basmala as ayah 0.
  bool get hasSeparateBasmala => number != 1 && number != 9;

  bool get isMeccan => revelationType.toLowerCase().startsWith('m');
  String get place => isMeccan ? 'مكية' : 'مدنية';
}

class HizbQuarter {
  const HizbQuarter({
    required this.hizb,
    required this.quarter,
    required this.rub,
    required this.page,
  });

  final int hizb;
  final int quarter;
  final int rub;
  final int page;
}

class TimelineEvent {
  const TimelineEvent({
    required this.timeMs,
    required this.wordId,
    required this.page,
  });

  final int timeMs;
  final int wordId;
  final int page;
}

class PageTimeline {
  PageTimeline({
    required this.page,
    required this.name,
    required this.durationMs,
    required this.startMs,
    required this.events,
  });

  final int page;
  final String name;
  final int durationMs;
  final int startMs;
  final List<TimelineEvent> events;

  /// Returns the word currently being recited at [position].
  int? wordAt(Duration position) {
    final ms = position.inMilliseconds;
    int? current;
    for (final event in events) {
      if (event.timeMs <= ms) {
        current = event.wordId;
      } else {
        break;
      }
    }
    return current;
  }

  factory PageTimeline.fromJson(int page, Map<String, dynamic> json) {
    final raw = (json['events'] as List<dynamic>? ?? const []);
    final events = <TimelineEvent>[];
    for (final item in raw) {
      final map = item as Map<String, dynamic>;
      final action = (map['action'] as String?)?.toLowerCase() ?? 'show';
      if (action != 'show') continue;
      events.add(
        TimelineEvent(
          timeMs: _asInt(map['time']),
          wordId: _asInt(map['word_id']),
          page: _asInt(map['page']),
        ),
      );
    }
    events.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    return PageTimeline(
      page: page,
      name: (json['name'] as String?) ?? 'Page $page',
      durationMs: _asInt(json['recording_duration']),
      startMs: _asInt(json['audio_start_pos']),
      events: events,
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }
}

class PageManifest {
  PageManifest({
    required this.images,
    required this.audio,
    required this.timelines,
  });

  final Set<int> images;
  final Set<int> audio;
  final Set<int> timelines;

  bool hasImage(int page) => images.contains(page);
  bool hasAudio(int page) => audio.contains(page);
  bool hasTimeline(int page) => timelines.contains(page);

  factory PageManifest.fromJson(Map<String, dynamic> json) {
    Set<int> parse(String key) => {
          for (final v in (json[key] as List<dynamic>? ?? const []))
            (v as num).toInt(),
        };
    return PageManifest(
      images: parse('images'),
      audio: parse('audio'),
      timelines: parse('timelines'),
    );
  }
}

class SearchHit {
  const SearchHit({required this.ayah, required this.words});

  final Ayah ayah;
  final List<QuranWord> words;
}

class Bookmark {
  Bookmark({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.createdAt,
    this.note = '',
  });

  final int surah;
  final int ayah;
  final int page;
  final DateTime createdAt;
  final String note;

  String get key => '$surah:$ayah';

  Map<String, dynamic> toJson() => {
        'surah': surah,
        'ayah': ayah,
        'page': page,
        'createdAt': createdAt.toIso8601String(),
        'note': note,
      };

  factory Bookmark.fromJson(Map<String, dynamic> json) => Bookmark(
        surah: (json['surah'] as num).toInt(),
        ayah: (json['ayah'] as num).toInt(),
        page: (json['page'] as num).toInt(),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        note: json['note'] as String? ?? '',
      );
}

class KhatmaPlan {
  KhatmaPlan({
    required this.startPage,
    required this.endPage,
    required this.pagesPerDay,
    required this.startDate,
    required this.readPages,
  });

  final int startPage;
  final int endPage;
  final int pagesPerDay;
  final DateTime startDate;
  final Set<int> readPages;

  int get totalPages => (endPage - startPage + 1).clamp(0, 604);
  int get readCount => readPages.length;
  double get progress => totalPages == 0 ? 0 : readCount / totalPages;
  int get daysNeeded =>
      pagesPerDay <= 0 ? 0 : (totalPages / pagesPerDay).ceil();

  DateTime get targetDate =>
      startDate.add(Duration(days: daysNeeded == 0 ? 0 : daysNeeded - 1));

  int get remaining => (totalPages - readCount).clamp(0, totalPages);

  Map<String, dynamic> toJson() => {
        'startPage': startPage,
        'endPage': endPage,
        'pagesPerDay': pagesPerDay,
        'startDate': startDate.toIso8601String(),
        'readPages': readPages.toList()..sort(),
      };

  factory KhatmaPlan.fromJson(Map<String, dynamic> json) => KhatmaPlan(
        startPage: (json['startPage'] as num?)?.toInt() ?? 1,
        endPage: (json['endPage'] as num?)?.toInt() ?? 604,
        pagesPerDay: (json['pagesPerDay'] as num?)?.toInt() ?? 20,
        startDate: DateTime.tryParse(json['startDate'] as String? ?? '') ??
            DateTime.now(),
        readPages: {
          for (final v in (json['readPages'] as List<dynamic>? ?? const []))
            (v as num).toInt(),
        },
      );

  static String encode(KhatmaPlan plan) => jsonEncode(plan.toJson());

  static KhatmaPlan? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return KhatmaPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

class LastRead {
  const LastRead({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.at,
  });

  final int surah;
  final int ayah;
  final int page;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'surah': surah,
        'ayah': ayah,
        'page': page,
        'at': at.toIso8601String(),
      };

  factory LastRead.fromJson(Map<String, dynamic> json) => LastRead(
        surah: (json['surah'] as num?)?.toInt() ?? 1,
        ayah: (json['ayah'] as num?)?.toInt() ?? 1,
        page: (json['page'] as num?)?.toInt() ?? 1,
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
      );

  static LastRead? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return LastRead.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static String encode(LastRead value) => jsonEncode(value.toJson());
}
