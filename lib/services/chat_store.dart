import '../models/message.dart';

/// In-memory per-musician chat history store.
/// Survives navigation within the app session.
class ChatStore {
  static final Map<String, List<ChatMessage>> _histories = {};

  static List<ChatMessage> getHistory(String musicianId) {
    return List.of(_histories[musicianId] ?? []);
  }

  static void saveHistory(String musicianId, List<ChatMessage> messages) {
    // Exclude loading placeholders from persistence
    _histories[musicianId] = messages.where((m) => !m.isLoading).toList();
  }

  static bool hasHistory(String musicianId) {
    final h = _histories[musicianId];
    return h != null && h.isNotEmpty;
  }
}
