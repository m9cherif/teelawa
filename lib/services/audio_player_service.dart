import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../data/models.dart';

/// Plays one Mushaf page of recitation and exposes the currently recited word
/// using the page timeline.
class RecitationController extends ChangeNotifier {
  RecitationController() {
    _subs.add(
      _player.onPositionChanged.listen((value) {
        position = value;
        _syncWord();
        notifyListeners();
      }),
    );
    _subs.add(
      _player.onDurationChanged.listen((value) {
        duration = value;
        notifyListeners();
      }),
    );
    _subs.add(
      _player.onPlayerStateChanged.listen((value) {
        playing = value == PlayerState.playing;
        notifyListeners();
      }),
    );
    _subs.add(
      _player.onPlayerComplete.listen((_) {
        playing = false;
        position = duration;
        _syncWord();
        notifyListeners();
      }),
    );
  }

  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subs = [];

  int? page;
  String? url;
  PageTimeline? timeline;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool playing = false;
  bool loading = false;
  double speed = 1.0;
  int? currentWordId;
  String? error;

  double get progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  Future<void> loadPage({
    required int page,
    required String url,
    PageTimeline? timeline,
    bool autoplay = false,
  }) async {
    if (this.page == page && this.url == url) {
      if (autoplay && !playing) await play();
      return;
    }
    loading = true;
    error = null;
    this.page = page;
    this.url = url;
    this.timeline = timeline;
    currentWordId = null;
    position = Duration.zero;
    duration = Duration.zero;
    notifyListeners();
    try {
      await _player.stop();
      await _player.setSourceUrl(url);
      await _player.setPlaybackRate(speed);
      if (autoplay) {
        await _player.resume();
      }
    } catch (e) {
      error = 'تعذر تشغيل التلاوة لهذه الصفحة.';
      debugPrint('RecitationController: $e');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> play() async {
    if (page == null || url == null) return;
    try {
      if (position >= duration && duration > Duration.zero) {
        await _player.seek(Duration.zero);
      }
      await _player.resume();
    } catch (e) {
      error = 'تعذر تشغيل التلاوة.';
      notifyListeners();
    }
  }

  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (_) {}
  }

  Future<void> toggle() async {
    if (playing) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seek(Duration value) async {
    try {
      await _player.seek(value);
      position = value;
      _syncWord();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> seekToWord(int wordId) async {
    final events = timeline?.events ?? const [];
    TimelineEvent? match;
    for (final event in events) {
      if (event.wordId == wordId) {
        match = event;
        break;
      }
    }
    if (match != null) {
      await seek(Duration(milliseconds: match.timeMs));
    }
  }

  Future<void> setSpeed(double value) async {
    speed = value.clamp(0.5, 2.0);
    try {
      await _player.setPlaybackRate(speed);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> clear() async {
    page = null;
    url = null;
    timeline = null;
    currentWordId = null;
    position = Duration.zero;
    duration = Duration.zero;
    playing = false;
    try {
      await _player.stop();
    } catch (_) {}
    notifyListeners();
  }

  void _syncWord() {
    final word = timeline?.wordAt(position);
    if (word != currentWordId) {
      currentWordId = word;
    }
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _player.dispose();
    super.dispose();
  }
}
