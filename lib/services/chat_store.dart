import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/message.dart';

/// 聊天历史 + 本地持久化
/// - 消息内容：序列化为 JSON 存入 SharedPreferences，App 重启后恢复
/// - 已聊过标识：Set<String> of musicianId
/// - 已问题目：per-musician Set<String>
class ChatStore {
  static final Map<String, List<ChatMessage>> _histories = {};
  static SharedPreferences? _prefs;

  static final Set<String> _chattedIds = {};
  static final Map<String, Set<String>> _askedQuestionsMap = {};

  static const _keyChattedIds  = 'chatted_musician_ids';
  static const _askPrefix      = 'asked_qs_';
  static const _historyPrefix  = 'history_msgs_';

  // ─── 初始化（app 启动时调用一次） ─────────────────────────────────────────────
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    // 恢复已聊过的音乐家 ID
    final chatted = _prefs!.getStringList(_keyChattedIds) ?? [];
    _chattedIds.addAll(chatted);

    // 恢复消息历史 + 已问题目
    for (final id in _chattedIds) {
      _loadHistoryFor(id);

      final asked = _prefs!.getStringList('$_askPrefix$id') ?? [];
      _askedQuestionsMap[id] = Set<String>.from(asked);
    }
  }

  static void _loadHistoryFor(String musicianId) {
    final jsonList = _prefs?.getStringList('$_historyPrefix$musicianId') ?? [];
    if (jsonList.isEmpty) return;
    try {
      _histories[musicianId] = jsonList
          .map((s) => ChatMessage.fromJson(
                jsonDecode(s) as Map<String, dynamic>,
              ))
          .toList();
    } catch (_) {
      // 数据损坏则丢弃，下次重新写入
      _prefs?.remove('$_historyPrefix$musicianId');
    }
  }

  // ─── 会话历史 ─────────────────────────────────────────────────────────────────
  static List<ChatMessage> getHistory(String musicianId) =>
      List.of(_histories[musicianId] ?? []);

  static void saveHistory(String musicianId, List<ChatMessage> messages) {
    final valid = messages.where((m) => !m.isLoading).toList();
    _histories[musicianId] = valid;

    if (valid.any((m) => m.role == MessageRole.user)) {
      _markChatted(musicianId);
      // 序列化并持久化消息列表
      final jsonList = valid.map((m) => jsonEncode(m.toJson())).toList();
      _prefs?.setStringList('$_historyPrefix$musicianId', jsonList);
    }
  }

  static void _markChatted(String id) {
    if (_chattedIds.add(id)) {
      _prefs?.setStringList(_keyChattedIds, _chattedIds.toList());
    }
  }

  /// 是否曾与该音乐家聊过（跨进程持久化）
  static bool hasHistory(String musicianId) =>
      _chattedIds.contains(musicianId);

  static void clearHistory(String musicianId) {
    _histories.remove(musicianId);
    _chattedIds.remove(musicianId);
    _askedQuestionsMap.remove(musicianId);
    _prefs?.setStringList(_keyChattedIds, _chattedIds.toList());
    _prefs?.remove('$_askPrefix$musicianId');
    _prefs?.remove('$_historyPrefix$musicianId');
  }

  // ─── 已问题目 ─────────────────────────────────────────────────────────────────
  static Set<String> getAskedQuestions(String musicianId) =>
      Set<String>.from(_askedQuestionsMap[musicianId] ?? {});

  static void recordAskedQuestion(String musicianId, String question) {
    _askedQuestionsMap.putIfAbsent(musicianId, () => {}).add(question);
    _prefs?.setStringList(
      '$_askPrefix$musicianId',
      _askedQuestionsMap[musicianId]!.toList(),
    );
  }

  static void clearAskedQuestions(String musicianId) {
    _askedQuestionsMap.remove(musicianId);
    _prefs?.remove('$_askPrefix$musicianId');
  }
}
