import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_settings.dart';

class LlmException implements Exception {
  const LlmException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LlmService {
  LlmService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> cleanUp({
    required String text,
    required AppSettings settings,
    required String apiKey,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const LlmException(
        'Add an API key in Settings before cleaning up notes.',
      );
    }
    final Uri? uri = Uri.tryParse(settings.llmBaseUrl.trim());
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const LlmException(
        'The LLM endpoint is not a valid URL. Update it in Settings.',
      );
    }

    final Map<String, Object?> payload = <String, Object?>{
      'model': settings.llmModel.trim(),
      'temperature': 0.2,
      'messages': <Map<String, String>>[
        <String, String>{
          'role': 'system',
          'content': 'You clean up classroom dictation notes. Fix sentence '
              'boundaries, punctuation, capitalization, and paragraph breaks. '
              'Do not add, remove, summarize, or rephrase content. Preserve '
              'names, numbers, technical terms, and the original meaning. '
              'Return only the cleaned notes as plain text without code '
              'fences or commentary.',
        },
        <String, String>{
          'role': 'user',
          'content': text,
        },
      ],
    };

    http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: <String, String>{
              'Authorization': 'Bearer ${apiKey.trim()}',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const LlmException(
        'The cleanup request timed out. Check your connection and try again.',
      );
    } catch (error) {
      throw LlmException(
        'Could not reach the cleanup service. Check your connection. ($error)',
      );
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const LlmException(
        'The API key was rejected. Check the key in Settings.',
      );
    }
    if (response.statusCode == 429) {
      throw const LlmException(
        'The cleanup service is rate limited. Wait a moment and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LlmException(
        'The cleanup service returned HTTP ${response.statusCode}. '
        'Check the endpoint and model in Settings.',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const LlmException(
        'The cleanup service returned an unreadable response.',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw const LlmException(
        'The cleanup service returned an unexpected response.',
      );
    }
    final Object? choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const LlmException(
        'The cleanup service did not return any text.',
      );
    }
    final Object? first = choices.first;
    if (first is! Map) {
      throw const LlmException(
        'The cleanup service did not return any text.',
      );
    }
    final Object? message = first['message'];
    if (message is! Map || message['content'] is! String) {
      throw const LlmException(
        'The cleanup service did not return any text.',
      );
    }

    String cleaned = (message['content']! as String).trim();
    cleaned = cleaned.replaceFirst(RegExp(r'^```(?:text|markdown)?\s*'), '');
    cleaned = cleaned.replaceFirst(RegExp(r'\s*```$'), '');
    cleaned = cleaned.trim();
    if (cleaned.isEmpty) {
      throw const LlmException(
        'The cleanup service returned an empty result.',
      );
    }
    return cleaned;
  }
}
