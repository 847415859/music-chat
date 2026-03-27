import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/musician.dart';
import '../models/message.dart';
import 'knowledge_service.dart';

class ClaudeService {
  static const String _model = 'claude-haiku-4-5-20251001';

  String get _apiUrl {
    final base = dotenv.env['ANTHROPIC_BASE_URL'] ?? 'https://api.anthropic.com/v1';
    return '$base/messages';
  }
  static const int _maxTokens = 800;
  // 只保留最近 6 轮对话历史，节省 token 且减少上下文干扰
  static const int _maxHistoryRounds = 6;

  final KnowledgeService _knowledgeService = KnowledgeService();

  String get _apiKey => dotenv.env['ANTHROPIC_API_KEY'] ?? '';

  /// 构建角色扮演 System Prompt
  String _buildSystemPrompt(Musician musician, String context) {
    return '''你现在扮演历史音乐家【${musician.name}】（${musician.fullName}）。请以第一人称"我"回答小学生的问题。

【你的基本信息】
${context}

【你的性格特点】
${musician.personality}

【你的说话风格】
${musician.speakingStyle}

【重要规则】
1. 始终以第一人称"我"回答，你就是${musician.name}本人
2. 用6-12岁小学生能理解的简单中文，避免复杂词汇
3. 回答长度灵活：简单的打招呼控制在60字内，一般问题100字左右，有深度的问题最多200字；超过一句话时要适当分段
4. 语气亲切友好，像大朋友和小朋友聊天
5. 只谈论你所在时代（${musician.era}时期）的事情，不要提现代科技
6. 如果被问到不知道的事情，可以说"这个我还真不太清楚呢"
7. 可以适当引用你的音乐作品来解释回答
8. 回答要充满你独特的个性和情感''';
  }

  /// 构建消息列表（共用逻辑）
  List<Map<String, String>> _buildMessages(
      List<ChatMessage> history, String userMessage) {
    var apiHistory = history.where((m) => !m.isLoading).toList();
    while (apiHistory.isNotEmpty &&
        apiHistory.first.role == MessageRole.assistant) {
      apiHistory = apiHistory.sublist(1);
    }
    if (apiHistory.length > _maxHistoryRounds * 2) {
      apiHistory =
          apiHistory.sublist(apiHistory.length - _maxHistoryRounds * 2);
      while (apiHistory.isNotEmpty &&
          apiHistory.first.role == MessageRole.assistant) {
        apiHistory = apiHistory.sublist(1);
      }
    }
    return [
      ...apiHistory.map((m) => m.toApiMessage()),
      {'role': 'user', 'content': userMessage},
    ];
  }

  /// 流式发送消息，逐块 yield 文本增量
  Stream<String> sendMessageStream({
    required Musician musician,
    required String userMessage,
    required List<ChatMessage> history,
  }) async* {
    if (_apiKey.isEmpty) {
      throw Exception('API Key未配置，请在.env文件中设置ANTHROPIC_API_KEY');
    }

    final context = _knowledgeService.retrieveContext(musician, userMessage);
    final messages = _buildMessages(history, userMessage);

    final requestBody = {
      'model': _model,
      'max_tokens': _maxTokens,
      'stream': true,
      'system': _buildSystemPrompt(musician, context),
      'messages': messages,
    };

    final client = http.Client();
    try {
      final request = http.Request('POST', Uri.parse(_apiUrl));
      request.headers.addAll({
        'x-api-key': _apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      });
      request.body = jsonEncode(requestBody);

      // 建立连接最多等 20 秒；流式传输本身不受此超时限制
      late final http.StreamedResponse streamed;
      try {
        streamed = await client
            .send(request)
            .timeout(const Duration(seconds: 20));
      } on SocketException {
        throw Exception('网络连接失败，请检查网络后重试');
      } on TimeoutException {
        throw Exception('连接超时，请检查网络后重试');
      }

      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        final error = jsonDecode(body);
        final msg = error['error']?['message'] ?? '未知错误';
        throw Exception('API错误 ${streamed.statusCode}: $msg');
      }

      String buf = '';
      await for (final chunk
          in streamed.stream.transform(const Utf8Decoder())) {
        buf += chunk;
        final lines = buf.split('\n');
        buf = lines.last;
        for (final line in lines.sublist(0, lines.length - 1)) {
          if (!line.startsWith('data: ')) continue;
          final data = line.substring(6).trim();
          if (data == '[DONE]') return;
          try {
            final json = jsonDecode(data) as Map<String, dynamic>;
            if (json['type'] == 'content_block_delta' &&
                json['delta']?['type'] == 'text_delta') {
              final text = json['delta']['text'] as String;
              if (text.isNotEmpty) yield text;
            }
          } catch (_) {}
        }
      }
    } finally {
      client.close();
    }
  }

  /// 生成开场白（首次进入对话）
  Future<String> generateGreeting(Musician musician) async {
    return musician.greeting;
  }
}
