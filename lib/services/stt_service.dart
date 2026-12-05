import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'smart_api.dart';

/// Microphone capture that works on every target: audio is captured as raw
/// 16-bit PCM and wrapped in a WAV container in memory (no temp files).
class SttService {
  final AudioRecorder _recorder = AudioRecorder();

  bool get isRecording => _recording;
  bool _recording = false;

  static const RecordConfig _config = RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: 16000,
    numChannels: 1,
    autoGain: true,
    echoCancel: true,
    noiseSuppress: true,
  );

  Future<bool> hasPermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  Future<Stream<Uint8List>?> startStream() async {
    if (_recording) return null;
    try {
      final stream = await _recorder.startStream(_config);
      _recording = true;
      return stream;
    } catch (_) {
      _recording = false;
      return null;
    }
  }

  Future<void> stop() async {
    if (!_recording) return;
    try {
      await _recorder.stop();
    } catch (_) {}
    _recording = false;
  }

  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } catch (_) {}
    _recording = false;
  }

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}

/// Accumulates realtime PCM chunks and transcribes them sequentially.
class LiveSttSession {
  LiveSttSession({
    required this.api,
    required this.onText,
    this.sampleRate = 16000,
    this.chunkSeconds = 1.4,
  });

  final SmartApi api;
  final void Function(String transcript) onText;
  final int sampleRate;
  final double chunkSeconds;

  final BytesBuilder _buffer = BytesBuilder(copy: false);
  bool _processing = false;
  bool _stopped = false;
  String transcript = '';

  int get _chunkBytes => (sampleRate * 2 * chunkSeconds).round();

  void add(Uint8List chunk) {
    if (_stopped) return;
    _buffer.add(chunk);
    unawaited(_pump());
  }

  Future<void> _pump() async {
    if (_processing) return;
    _processing = true;
    try {
      while (!_stopped && _buffer.length >= _chunkBytes) {
        final all = _buffer.takeBytes();
        final chunk = Uint8List.sublistView(all, 0, _chunkBytes);
        final rest = Uint8List.sublistView(all, _chunkBytes);
        if (rest.isNotEmpty) _buffer.add(rest);
        await _send(chunk);
      }
    } finally {
      _processing = false;
      if (!_stopped && _buffer.length >= _chunkBytes) {
        unawaited(_pump());
      }
    }
  }

  Future<void> _send(Uint8List pcm) async {
    try {
      final result = await api.transcribePcm16(pcm, sampleRate: sampleRate);
      if (result.hasText) {
        transcript = '${transcript.trim()} ${result.text}'.trim();
        onText(transcript);
      }
    } catch (_) {
      // Keep the session alive; a single failed segment is not fatal.
    }
  }

  Future<void> flush() async {
    if (_buffer.length > sampleRate) {
      final remaining = _buffer.takeBytes();
      await _send(remaining);
    }
  }

  void stop() {
    _stopped = true;
  }
}

/// Wraps raw little-endian 16-bit PCM in a minimal WAV header.
Uint8List wavFromPcm16(
  Uint8List pcm, {
  int sampleRate = 16000,
  int channels = 1,
}) {
  final dataSize = pcm.length;
  final byteRate = sampleRate * channels * 2;
  final blockAlign = channels * 2;
  final header = ByteData(44);

  void ascii(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      header.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  header.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little); // PCM
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, dataSize, Endian.little);

  final out = BytesBuilder(copy: false)
    ..add(header.buffer.asUint8List())
    ..add(pcm);
  return out.toBytes();
}
