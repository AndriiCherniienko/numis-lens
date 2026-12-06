/// Settings for an OpenAI-compatible vision endpoint. Works with Gemini's
/// OpenAI compatibility layer, OpenAI, OpenRouter or a self-hosted server.
class OnlineAiConfig {
  const OnlineAiConfig({
    required this.enabled,
    required this.baseUrl,
    required this.model,
    required this.apiKey,
  });

  static const defaultBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/openai';
  static const defaultModel = 'gemini-3.5-flash-lite';

  static const empty = OnlineAiConfig(
    enabled: false,
    baseUrl: defaultBaseUrl,
    model: defaultModel,
    apiKey: '',
  );

  final bool enabled;
  final String baseUrl;
  final String model;
  final String apiKey;

  bool get isReady =>
      enabled &&
      baseUrl.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty;

  OnlineAiConfig copyWith({
    bool? enabled,
    String? baseUrl,
    String? model,
    String? apiKey,
  }) {
    return OnlineAiConfig(
      enabled: enabled ?? this.enabled,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
      apiKey: apiKey ?? this.apiKey,
    );
  }
}
