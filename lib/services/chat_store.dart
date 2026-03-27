import 'package:shared_preferences/shared_preferences.dart';
import '../models/message.dart';

/// 聊天历史 + 持久化存储（已聊过标识、已问题目）
class ChatStore {
  // ─── 内存缓存 ────────────────────────────────────────────────────────────────
  static final Map<String, List<ChatMessage>> _histories = {};
  static SharedPreferences? _prefs;

  /// 已与哪些音乐家聊过（持久化到 SharedPreferences）
  static final Set<String> _chattedIds = {};

  /// 每位音乐家已问过的题目（持久化到 SharedPreferences）
  static final Map<String, Set<String>> _askedQuestionsMap = {};

  static const _keyChattedIds = 'chatted_musician_ids';
  static const _askPrefix = 'asked_qs_';

  // ─── 初始化（app 启动时调用一次）────────────────────────────────────────────
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    // 恢复已聊过的音乐家 ID
    final chatted = _prefs!.getStringList(_keyChattedIds) ?? [];
    _chattedIds.addAll(chatted);

    // 恢复每位音乐家已问过的题目
    for (final id in _chattedIds) {
      final asked = _prefs!.getStringList('$_askPrefix$id') ?? [];
      _askedQuestionsMap[id] = Set<String>.from(asked);
    }
  }

  // ─── 会话历史（内存，不跨进程持久化） ────────────────────────────────────────
  static List<ChatMessage> getHistory(String musicianId) =>
      List.of(_histories[musicianId] ?? []);

  static void saveHistory(String musicianId, List<ChatMessage> messages) {
    final valid = messages.where((m) => !m.isLoading).toList();
    _histories[musicianId] = valid;
    // 有用户消息才算"聊过"
    if (valid.any((m) => m.role == MessageRole.user)) {
      _markChatted(musicianId);
    }
  }

  static void _markChatted(String id) {
    if (_chattedIds.add(id)) {
      _prefs?.setStringList(_keyChattedIds, _chattedIds.toList());
    }
  }

  /// 是否曾与该音乐家聊过（持久化，跨进程有效）
  static bool hasHistory(String musicianId) =>
      _chattedIds.contains(musicianId);

  static void clearHistory(String musicianId) {
    _histories.remove(musicianId);
    _chattedIds.remove(musicianId);
    _askedQuestionsMap.remove(musicianId);
    _prefs?.setStringList(_keyChattedIds, _chattedIds.toList());
    _prefs?.remove('$_askPrefix$musicianId');
  }

  // ─── 已问题目 ────────────────────────────────────────────────────────────────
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
