class AppConstants {
  AppConstants._();

  static const String appName = 'Teelawa';
  static const String appNameArabic = 'تلاوة';
  static const int totalPages = 604;
  static const int totalSurahs = 114;

  /// Smart router endpoints.
  static const String aiUrl = String.fromEnvironment(
    'SMART_AI_URL',
    defaultValue: 'https://smart.chrif.net/v1/chat/completions',
  );
  static const String ocrUrl = String.fromEnvironment(
    'SMART_OCR_URL',
    defaultValue: 'https://smart.chrif.net/ocr',
  );
  static const String sttUrl = String.fromEnvironment(
    'SMART_STT_URL',
    defaultValue: 'https://smart.chrif.net/stt',
  );

  /// Quran data is streamed from a CDN; small metadata is bundled.
  static const String quranCdn = String.fromEnvironment(
    'QURAN_CDN',
    defaultValue:
        'https://cdn.jsdelivr.net/gh/m9cherif/flutter_quran_data@main',
  );

  static String page3(int page) => page.toString().padLeft(3, '0');

  static String pageImageUrl(int page) =>
      '$quranCdn/png/page${page3(page)}.png';

  static String pageAudioUrl(int page, {String? base}) {
    final root = (base == null || base.trim().isEmpty) ? quranCdn : base.trim();
    return '${root.replaceAll(RegExp(r'/+$'), '')}/audio/${page3(page)}.mp3';
  }
}
