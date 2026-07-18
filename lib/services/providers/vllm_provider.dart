import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/message.dart';
import '../llm_provider.dart';

/// vLLM (ローカル / リモート OpenAI互換) 用プロバイダー
class VllmProvider implements LlmProvider {
  @override
  final LlmProviderConfig config;
  final http.Client _client;

  VllmProvider({
    required this.config,
    http.Client? client,
  }) : _client = client ?? http.Client();

  Map<String, String> _getHeaders() {
    final headers = {'Content-Type': 'application/json'};
    if (config.apiKey != null && config.apiKey!.isNotEmpty) {
      headers['Authorization'] = 'Bearer ${config.apiKey}';
    }
    return headers;
  }

  @override
  Future<bool> testConnection() async {
    try {
      final response = await _client.get(
        Uri.parse('${config.baseUrl}/models'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<List<String>> getModels() async {
    try {
      final response = await _client.get(
        Uri.parse('${config.baseUrl}/models'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final models = (data['data'] as List?)?.map((e) => e['id'] as String).toList();
        return models ?? [];
      }
      return [];
    } catch (e) {
      // エラー時は空リストを返す
      return [];
    }
  }

  @override
  Future<String> getChatCompletion(List<Message> messages) async {
    final response = await _client.post(
      Uri.parse('${config.baseUrl}/chat/completions'),
      headers: _getHeaders(),
      body: jsonEncode({
        'model': config.model ?? 'default',
        'messages': messages.map(_toOpenAIFormat).toList(),
      }),
    ).timeout(const Duration(seconds: 120));

    if (response.statusCode != 200) {
      throw Exception('vLLM API error: ${response.statusCode} - ${response.body}');
    }

    final data = jsonDecode(response.body);
    return data['choices'][0]['message']['content'] ?? '';
  }

  @override
  Stream<String> streamChatCompletion(List<Message> messages) async* {
    final request = http.Request(
      'POST',
      Uri.parse('${config.baseUrl}/chat/completions'),
    );
    request.headers.addAll(_getHeaders());
    request.body = jsonEncode({
      'model': config.model ?? 'default',
      'messages': messages.map(_toOpenAIFormat).toList(),
      'stream': true,
    });

    final response = await _client.send(request);
    
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      for (final line in chunk.split('\n')) {
        if (line.startsWith('data: ') && !line.contains('[DONE]')) {
          try {
            final data = jsonDecode(line.substring(6));
            final content = data['choices']?[0]?['delta']?['content'];
            if (content != null) {
              yield content;
            }
          } catch (e) {
            // パースエラーは無視
          }
        }
      }
    }
  }

  /// OpenAI APIフォーマットに変換
  Map<String, dynamic> _toOpenAIFormat(Message msg) {
    String role;
    switch (msg.role) {
      case MessageRole.system:
        role = 'system';
        break;
      case MessageRole.assistant:
      case MessageRole.watson:
        role = 'assistant';
        break;
      case MessageRole.user:
        role = 'user';
    }
    return {
      'role': role,
      'content': msg.content,
    };
  }

  @override
  void dispose() {
    _client.close();
  }
}
