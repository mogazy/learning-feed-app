enum AiProvider {
  gemini,
  claude,
  openai;

  String get displayName {
    switch (this) {
      case AiProvider.gemini:
        return 'Gemini';
      case AiProvider.claude:
        return 'Claude';
      case AiProvider.openai:
        return 'ChatGPT (OpenAI)';
    }
  }
}

enum AiAction {
  summarize,
  explainSimply,
}

class AiError implements Exception {
  final AiErrorType type;
  final String message;

  const AiError(this.type, this.message);

  @override
  String toString() => message;
}

enum AiErrorType {
  missingKey,
  invalidKey,
  quotaOrNetwork,
  textTooLong,
  unknown,
}
