import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

enum AppThemeStyle { system, light, dark, sepia }

class UserStore extends ChangeNotifier {
  static const _kTheme = 'theme_style';
  static const _kFontScale = 'font_scale';
  static const _kLastRead = 'last_read';
  static const _kBookmarks = 'bookmarks';
  static const _kKhatma = 'khatma';
  static const _kAudioBase = 'audio_base';
  static const _kAutoScroll = 'auto_scroll';

  SharedPreferences? _prefs;

  AppThemeStyle themeStyle = AppThemeStyle.system;
  double fontScale = 1.0;
  LastRead? lastRead;
  List<Bookmark> bookmarks = [];
  KhatmaPlan? khatma;
  String audioBase = '';
  bool autoScroll = true;

  ThemeMode get themeMode {
    switch (themeStyle) {
      case AppThemeStyle.light:
      case AppThemeStyle.sepia:
        return ThemeMode.light;
      case AppThemeStyle.dark:
        return ThemeMode.dark;
      case AppThemeStyle.system:
        return ThemeMode.system;
    }
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final themeIndex = _prefs?.getInt(_kTheme) ?? 0;
    themeStyle = AppThemeStyle.values[
        themeIndex.clamp(0, AppThemeStyle.values.length - 1)];
    fontScale = _prefs?.getDouble(_kFontScale) ?? 1.0;
    lastRead = LastRead.decode(_prefs?.getString(_kLastRead));
    khatma = KhatmaPlan.decode(_prefs?.getString(_kKhatma));
    audioBase = _prefs?.getString(_kAudioBase) ?? '';
    autoScroll = _prefs?.getBool(_kAutoScroll) ?? true;

    final rawBookmarks = _prefs?.getString(_kBookmarks);
    if (rawBookmarks != null && rawBookmarks.isNotEmpty) {
      try {
        final list = jsonDecode(rawBookmarks) as List<dynamic>;
        bookmarks = [
          for (final item in list)
            Bookmark.fromJson(item as Map<String, dynamic>),
        ];
      } catch (_) {
        bookmarks = [];
      }
    }
  }

  Future<void> setThemeStyle(AppThemeStyle style) async {
    themeStyle = style;
    await _prefs?.setInt(_kTheme, style.index);
    notifyListeners();
  }

  Future<void> setFontScale(double value) async {
    fontScale = value.clamp(0.8, 1.8);
    await _prefs?.setDouble(_kFontScale, fontScale);
    notifyListeners();
  }

  Future<void> setAutoScroll(bool value) async {
    autoScroll = value;
    await _prefs?.setBool(_kAutoScroll, value);
    notifyListeners();
  }

  Future<void> setAudioBase(String value) async {
    audioBase = value.trim();
    await _prefs?.setString(_kAudioBase, audioBase);
    notifyListeners();
  }

  Future<void> setLastRead(int surah, int ayah, int page) async {
    lastRead = LastRead(
      surah: surah,
      ayah: ayah,
      page: page,
      at: DateTime.now(),
    );
    await _prefs?.setString(_kLastRead, LastRead.encode(lastRead!));
    notifyListeners();
  }

  bool isBookmarked(int surah, int ayah) =>
      bookmarks.any((b) => b.surah == surah && b.ayah == ayah);

  Future<bool> toggleBookmark({
    required int surah,
    required int ayah,
    required int page,
    String note = '',
  }) async {
    final key = '$surah:$ayah';
    final existing = bookmarks.indexWhere((b) => b.key == key);
    final added = existing < 0;
    if (added) {
      bookmarks.insert(
        0,
        Bookmark(
          surah: surah,
          ayah: ayah,
          page: page,
          createdAt: DateTime.now(),
          note: note,
        ),
      );
    } else {
      bookmarks.removeAt(existing);
    }
    await _persistBookmarks();
    notifyListeners();
    return added;
  }

  Future<void> removeBookmark(String key) async {
    bookmarks.removeWhere((b) => b.key == key);
    await _persistBookmarks();
    notifyListeners();
  }

  Future<void> _persistBookmarks() async {
    final encoded = jsonEncode([for (final b in bookmarks) b.toJson()]);
    await _prefs?.setString(_kBookmarks, encoded);
  }

  Future<void> saveKhatma(KhatmaPlan plan) async {
    khatma = plan;
    await _prefs?.setString(_kKhatma, KhatmaPlan.encode(plan));
    notifyListeners();
  }

  Future<void> clearKhatma() async {
    khatma = null;
    await _prefs?.remove(_kKhatma);
    notifyListeners();
  }

  Future<void> markPageRead(int page, bool read) async {
    final plan = khatma;
    if (plan == null) return;
    if (read) {
      plan.readPages.add(page);
    } else {
      plan.readPages.remove(page);
    }
    await _prefs?.setString(_kKhatma, KhatmaPlan.encode(plan));
    notifyListeners();
  }

  Future<void> markPagesRead(Iterable<int> pages) async {
    final plan = khatma;
    if (plan == null) return;
    plan.readPages.addAll(pages);
    await _prefs?.setString(_kKhatma, KhatmaPlan.encode(plan));
    notifyListeners();
  }

  int get bookmarkCount => bookmarks.length;
}
