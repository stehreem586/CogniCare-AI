import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/models/emotion_models.dart';

/// HTTP client for the Module 2 emotion service (`emotion_service/`).
///
/// Configure the address at build time:
///   flutter run --dart-define=EMOTION_API_URL=https://your-server
///   (optional) --dart-define=EMOTION_API_KEY=shared-secret
///
/// Defaults: the Android emulator reaches the host machine at 10.0.2.2,
/// everything else at localhost.
class EmotionApiClient {
  EmotionApiClient({http.Client? client, String? baseUrl, String? apiKey})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? defaultBaseUrl,
      _apiKey = apiKey ?? const String.fromEnvironment('EMOTION_API_KEY');

  final http.Client _client;
  final String baseUrl;
  final String _apiKey;

  static const Duration timeout = Duration(seconds: 45);

  static String get defaultBaseUrl {
    const configured = String.fromEnvironment('EMOTION_API_URL');
    if (configured.isNotEmpty) return configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  Uri _uri(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Map<String, String> get _headers => {
    if (_apiKey.isNotEmpty) 'X-API-Key': _apiKey,
  };

  Future<bool> isReachable() async {
    try {
      final response = await _client
          .get(_uri('/health'), headers: _headers)
          .timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// FE-4: send any combination of text, a face photo and a voice note.
  Future<EmotionAnalysisResult> analyzeMultimodal({
    String? text,
    Uint8List? imageBytes,
    String imageName = 'face.jpg',
    Uint8List? audioBytes,
    String audioName = 'voice.wav',
  }) async {
    final request = http.MultipartRequest('POST', _uri('/analyze/multimodal'))
      ..headers.addAll(_headers);
    final trimmed = text?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      request.fields['text'] = trimmed;
    }
    if (imageBytes != null && imageBytes.isNotEmpty) {
      request.files.add(
        http.MultipartFile.fromBytes('image', imageBytes, filename: imageName),
      );
    }
    if (audioBytes != null && audioBytes.isNotEmpty) {
      request.files.add(
        http.MultipartFile.fromBytes('audio', audioBytes, filename: audioName),
      );
    }

    final streamed = await _client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      String detail = 'Emotion service error (${response.statusCode}).';
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['detail'] != null) {
          detail = body['detail'].toString();
        }
      } catch (_) {}
      throw EmotionServiceException(detail, statusCode: response.statusCode);
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map<String, dynamic>) {
      throw const EmotionServiceException('Unexpected response from the emotion service.');
    }
    return EmotionAnalysisResult.fromApi(body);
  }

  void close() => _client.close();
}

class EmotionServiceException implements Exception {
  const EmotionServiceException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  /// 4xx errors are about the input; retrying on-device will not help with
  /// a photo or a recording, so the caller shows the message instead.
  bool get isClientError =>
      statusCode != null && statusCode! >= 400 && statusCode! < 500;

  @override
  String toString() => message;
}
