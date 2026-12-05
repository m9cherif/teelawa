import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../core/constants.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatMessage {
  const ChatMessage(this.role, this.content);

  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

class OcrResult {
  const OcrResult({
    required this.text,
    required this.provider,
    required this.score,
    required this.elapsedMs,
  });

  final String text;
  final String provider;
  final double score;
  final int elapsedMs;

  bool get hasText => text.trim().isNotEmpty;
}

class SttResult {
  const SttResult({
    required this.text,
    required this.provider,
    required this.latencyMs,
  });

  final String text;
  final String provider;
  final int latencyMs;

  bool get hasText => text.trim().isNotEmpty;
}

/// Thin client for the keyless smart.chrif.net routers (AI, OCR, STT).
class SmartApi {
  SmartApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const int _maxOcrUploadBytes = 1000 * 1024;
  static const int _maxOcrSide = 2000;

  Future<String> chat({
    required List<ChatMessage> messages,
    String model = 'auto',
    int maxTokens = 1600,
    double temperature = 0.6,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final response = await _client
        .post(
          Uri.parse(AppConstants.aiUrl),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': model,
            'messages': [for (final m in messages) m.toJson()],
            'max_tokens': maxTokens,
            'temperature': temperature,
          }),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw ApiException(
        'تعذر الوصول إلى خدمة الذكاء الاصطناعي (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw ApiException('استجابة غير صالحة من خدمة الذكاء الاصطناعي.');
    }
    final content = decoded['choices']?[0]?['message']?['content'];
    if (content is String && content.trim().isNotEmpty) {
      return content.trim();
    }
    throw ApiException('لم تُرجع خدمة الذكاء الاصطناعي أي نص.');
  }

  Future<OcrResult> ocr(
    Uint8List bytes, {
    String mime = 'image/jpeg',
    String language = 'auto',
    Duration timeout = const Duration(seconds: 90),
  }) async {
    if (bytes.isEmpty) {
      throw ApiException('الصورة فارغة.');
    }

    var upload = bytes;
    var uploadMime = mime;
    if (bytes.length > 900 * 1024) {
      final shrunk = await _shrink(bytes);
      if (shrunk != null) {
        upload = shrunk;
        uploadMime = 'image/jpeg';
      }
    }

    final response = await _client
        .post(
          Uri.parse(AppConstants.ocrUrl),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'image_base64': base64Encode(upload),
            'mime': uploadMime,
            'language': language,
          }),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw ApiException(
        'تعذر التعرف على النص (${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['ok'] != true) {
      throw ApiException('لم يتمكن محرك OCR من قراءة الصورة.');
    }
    final text = (decoded['text'] ?? '').toString().trim();
    if (text.isEmpty) {
      throw ApiException('لم يُعثر على نص في الصورة.');
    }
    return OcrResult(
      text: text,
      provider: (decoded['provider'] ?? 'router').toString(),
      score: (decoded['score'] as num?)?.toDouble() ?? 0,
      elapsedMs: (decoded['elapsed_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Future<SttResult> transcribeBytes(
    Uint8List bytes, {
    String filename = 'recording.wav',
    String language = 'ar',
    Duration timeout = const Duration(seconds: 90),
  }) async {
    if (bytes.isEmpty) {
      throw ApiException('لا يوجد تسجيل صوتي.');
    }
    final request = http.MultipartRequest('POST', Uri.parse(AppConstants.sttUrl))
      ..fields['language'] = language
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
    final streamed = await _client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed);
    return _parseStt(response);
  }

  Future<SttResult> transcribePcm16(
    Uint8List pcm16, {
    int sampleRate = 16000,
    String language = 'ar',
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (pcm16.length < 640) {
      return const SttResult(text: '', provider: 'router', latencyMs: 0);
    }
    final float32 = pcm16ToFloat32Bytes(pcm16);
    final response = await _client
        .post(
          Uri.parse(AppConstants.sttUrl),
          headers: {
            'Content-Type': 'application/octet-stream',
            'X-Audio-Format': 'pcm_f32',
            'X-Sample-Rate': '$sampleRate',
            'X-Language': language,
            'Accept': 'application/json',
          },
          body: float32,
        )
        .timeout(timeout);
    return _parseStt(response);
  }

  SttResult _parseStt(http.Response response) {
    if (response.statusCode != 200) {
      throw ApiException(
        'تعذر تحويل الكلام إلى نص (${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['ok'] != true) {
      throw ApiException('لم يتمكن المحرك من فهم التسجيل.');
    }
    final router = decoded['x_router'];
    return SttResult(
      text: (decoded['text'] ?? '').toString().trim(),
      provider: (decoded['provider'] ?? 'router').toString(),
      latencyMs: router is Map
          ? ((router['latency_ms'] as num?)?.toInt() ?? 0)
          : 0,
    );
  }

  Future<Uint8List?> _shrink(Uint8List bytes) async {
    try {
      if (kIsWeb) return _shrinkSync(bytes);
      return await compute(_shrinkSync, bytes);
    } catch (_) {
      return _shrinkSync(bytes);
    }
  }

  void dispose() => _client.close();
}

Uint8List? _shrinkSync(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var image = decoded;
    if (image.width > SmartApi._maxOcrSide ||
        image.height > SmartApi._maxOcrSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: SmartApi._maxOcrSide)
          : img.copyResize(image, height: SmartApi._maxOcrSide);
    }
    var quality = 88;
    var out = Uint8List.fromList(img.encodeJpg(image, quality: quality));
    while (out.length > SmartApi._maxOcrUploadBytes && quality > 50) {
      quality -= 8;
      out = Uint8List.fromList(img.encodeJpg(image, quality: quality));
    }
    return out;
  } catch (_) {
    return null;
  }
}

Uint8List pcm16ToFloat32Bytes(Uint8List pcm16) {
  final count = pcm16.length ~/ 2;
  final out = Float32List(count);
  final view = ByteData.sublistView(pcm16);
  for (var i = 0; i < count; i++) {
    out[i] = view.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return out.buffer.asUint8List(0, count * 4);
}
