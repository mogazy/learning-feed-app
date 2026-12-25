import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/ai_models.dart';

class AiService {
  static const int maxInputChars = 24000;

  Future<List<String>> validateKeyAndFetchModels(
    AiProvider provider,
    String apiKey,
  ) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiError(AiErrorType.missingKey, 'API key is empty.');
    }

    try {
      switch (provider) {
        case AiProvider.gemini:
          final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models?key=$key',
          );
          final res = await http.get(uri).timeout(const Duration(seconds: 15));
          if (res.statusCode == 400 || res.statusCode == 401 || res.statusCode == 403) {
            throw const AiError(AiErrorType.invalidKey, 'Invalid Gemini API key.');
          }
          if (res.statusCode != 200) {
            throw AiError(AiErrorType.quotaOrNetwork, 'HTTP ${res.statusCode}');
          }
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final models = (data['models'] as List<dynamic>? ?? [])
              .where((m) {
                final methods = List<String>.from(
                  m['supportedGenerationMethods'] ?? [],
                );
                final name = (m['name'] as String? ?? '').toLowerCase();
                return methods.contains('generateContent') &&
                    name.contains('gemini') &&
                    !name.contains('embedding') &&
                    !name.contains('imagen') &&
                    !name.contains('veo') &&
                    !name.contains('-tts') &&
                    !name.contains('-image') &&
                    !name.contains('audio') &&
                    !name.contains('lyria') &&
                    !name.contains('robotics') &&
                    !name.contains('computer-use') &&
                    !name.contains('aqa');
              })
              .map((m) => (m['name'] as String).replaceFirst('models/', ''))
              .toList();
          return models.isNotEmpty
              ? models
              : ['gemini-2.5-flash', 'gemini-2.5-pro'];

        case AiProvider.openai:
          final uri = Uri.parse('https://api.openai.com/v1/models');
          final res = await http
              .get(uri, headers: {'Authorization': 'Bearer $key'})
              .timeout(const Duration(seconds: 15));
          if (res.statusCode == 401 || res.statusCode == 403) {
            throw const AiError(AiErrorType.invalidKey, 'Invalid OpenAI API key.');
          }
          if (res.statusCode != 200) {
            throw AiError(AiErrorType.quotaOrNetwork, 'HTTP ${res.statusCode}');
          }
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final models = (data['data'] as List<dynamic>? ?? [])
              .map((m) => m['id'] as String)
              .where((id) {
                final lower = id.toLowerCase();
                return (lower.startsWith('gpt-') ||
                        lower.startsWith('o1') ||
                        lower.startsWith('o3') ||
                        lower.startsWith('o4')) &&
                    !lower.contains('audio') &&
                    !lower.contains('realtime') &&
                    !lower.contains('tts') &&
                    !lower.contains('transcribe') &&
                    !lower.contains('image') &&
                    !lower.contains('dall-e') &&
                    !lower.contains('whisper');
              })
              .toList()
            ..sort();
          return models.isNotEmpty ? models : ['gpt-4o-mini', 'gpt-4o'];

        case AiProvider.claude:
          final uri = Uri.parse('https://api.anthropic.com/v1/models');
          final res = await http.get(
            uri,
            headers: {
              'x-api-key': key,
              'anthropic-version': '2023-06-01',
            },
          ).timeout(const Duration(seconds: 15));
          if (res.statusCode == 401 || res.statusCode == 403) {
            throw const AiError(AiErrorType.invalidKey, 'Invalid Claude API key.');
          }
          if (res.statusCode != 200) {
            throw AiError(AiErrorType.quotaOrNetwork, 'HTTP ${res.statusCode}');
          }
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final models = (data['data'] as List<dynamic>? ?? [])
              .map((m) => m['id'] as String)
              .where((id) => id.toLowerCase().contains('claude'))
              .toList();
          return models.isNotEmpty
              ? models
              : ['claude-3-5-sonnet-latest', 'claude-3-5-haiku-latest'];
      }
    } on AiError {
      rethrow;
    } on SocketException {
      throw const AiError(AiErrorType.quotaOrNetwork, 'Network unavailable.');
    } catch (e) {
      throw AiError(AiErrorType.unknown, e.toString());
    }
  }

  Future<String> runTextAction({
    required AiProvider provider,
    required String? apiKey,
    required String? model,
    required AiAction action,
    required String text,
    required bool isArabic,
  }) async {
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw const AiError(AiErrorType.missingKey, 'Missing API key.');
    }

    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw const AiError(AiErrorType.unknown, 'No text available to process.');
    }

    final safeText = trimmedText.length > maxInputChars
        ? '${trimmedText.substring(0, maxInputChars)}\n\n[Truncated for quota/size safety]'
        : trimmedText;

    final instruction = action == AiAction.summarize
        ? (isArabic
            ? 'لخّص النص التالي بشكل منظم ومفيد باستخدام نقاط واضحة وعناوين فرعية (Markdown):'
            : 'Summarize the following text clearly with structured headings and bullet points (Markdown):')
        : (isArabic
            ? 'اشرح النص التالي بأسلوب مبسط وواضح يناسب غير المتخصصين مع أمثلة قصيرة (Markdown):'
            : 'Explain the following text simply for a general audience with short examples (Markdown):');

    final prompt = '$instruction\n\n$safeText';

    try {
      switch (provider) {
        case AiProvider.gemini:
          final m = model ?? 'gemini-2.5-flash';
          final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent?key=${apiKey.trim()}',
          );
          final res = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'contents': [
                    {
                      'parts': [
                        {'text': prompt}
                      ]
                    }
                  ]
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = data['candidates'] as List<dynamic>? ?? [];
          if (candidates.isEmpty) {
            throw const AiError(AiErrorType.unknown, 'Empty Gemini response.');
          }
          return candidates[0]['content']['parts'][0]['text'] as String;

        case AiProvider.openai:
          final m = model ?? 'gpt-4o-mini';
          final uri = Uri.parse('https://api.openai.com/v1/chat/completions');
          final res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${apiKey.trim()}',
                },
                body: jsonEncode({
                  'model': m,
                  'messages': [
                    {'role': 'user', 'content': prompt}
                  ],
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return data['choices'][0]['message']['content'] as String;

        case AiProvider.claude:
          final m = model ?? 'claude-3-5-haiku-latest';
          final uri = Uri.parse('https://api.anthropic.com/v1/messages');
          final res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'x-api-key': apiKey.trim(),
                  'anthropic-version': '2023-06-01',
                },
                body: jsonEncode({
                  'model': m,
                  'max_tokens': 1024,
                  'messages': [
                    {'role': 'user', 'content': prompt}
                  ],
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return data['content'][0]['text'] as String;
      }
    } on AiError {
      rethrow;
    } on SocketException {
      throw const AiError(AiErrorType.quotaOrNetwork, 'Network error.');
    } catch (e) {
      throw AiError(AiErrorType.unknown, e.toString());
    }
  }

  Future<String> askAboutArticle({
    required AiProvider provider,
    required String? apiKey,
    required String? model,
    required String articleTitle,
    required String articleContent,
    required String question,
    required bool isArabic,
  }) async {
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw const AiError(AiErrorType.missingKey, 'Missing API key.');
    }

    final cleanQuestion = question.trim();
    if (cleanQuestion.isEmpty) {
      throw const AiError(AiErrorType.unknown, 'Question is empty.');
    }

    final contextBody = articleContent.trim();
    final safeContext = contextBody.length > maxInputChars
        ? '${contextBody.substring(0, maxInputChars)}\n\n[Truncated]'
        : contextBody;

    final prompt = isArabic
        ? 'أنت مساعد قراءة ذكي. أجب عن سؤال المستخدم بإيجاز ووضوح بالاعتماد على سياق المقال التالي:\n\n'
            'عنوان المقال: $articleTitle\n'
            'المحتوى:\n$safeContext\n\n'
            'سؤال المستخدم: $cleanQuestion'
        : 'You are a concise reading assistant. Answer the user question clearly based on the following article context:\n\n'
            'Title: $articleTitle\n'
            'Content:\n$safeContext\n\n'
            'Question: $cleanQuestion';

    try {
      switch (provider) {
        case AiProvider.gemini:
          final m = model ?? 'gemini-2.5-flash';
          final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent?key=${apiKey.trim()}',
          );
          final res = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'contents': [
                    {
                      'parts': [
                        {'text': prompt}
                      ]
                    }
                  ]
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = data['candidates'] as List<dynamic>? ?? [];
          if (candidates.isEmpty) {
            throw const AiError(AiErrorType.unknown, 'Empty Gemini response.');
          }
          return candidates[0]['content']['parts'][0]['text'] as String;

        case AiProvider.openai:
          final m = model ?? 'gpt-4o-mini';
          final uri = Uri.parse('https://api.openai.com/v1/chat/completions');
          final res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${apiKey.trim()}',
                },
                body: jsonEncode({
                  'model': m,
                  'messages': [
                    {'role': 'user', 'content': prompt}
                  ],
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return data['choices'][0]['message']['content'] as String;

        case AiProvider.claude:
          final m = model ?? 'claude-3-5-haiku-latest';
          final uri = Uri.parse('https://api.anthropic.com/v1/messages');
          final res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'x-api-key': apiKey.trim(),
                  'anthropic-version': '2023-06-01',
                },
                body: jsonEncode({
                  'model': m,
                  'max_tokens': 1024,
                  'messages': [
                    {'role': 'user', 'content': prompt}
                  ],
                }),
              )
              .timeout(const Duration(seconds: 45));
          _checkStatus(res.statusCode);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return data['content'][0]['text'] as String;
      }
    } on AiError {
      rethrow;
    } on SocketException {
      throw const AiError(AiErrorType.quotaOrNetwork, 'Network error.');
    } catch (e) {
      throw AiError(AiErrorType.unknown, e.toString());
    }
  }

  void _checkStatus(int code) {
    if (code == 401 || code == 403) {
      throw const AiError(AiErrorType.invalidKey, 'Invalid API key.');
    }
    if (code == 429 || code >= 500) {
      throw AiError(AiErrorType.quotaOrNetwork, 'Quota or server error ($code).');
    }
    if (code < 200 || code >= 300) {
      throw AiError(AiErrorType.unknown, 'Unexpected HTTP $code.');
    }
  }
}
