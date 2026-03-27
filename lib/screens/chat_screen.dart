import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/musician.dart';
import '../models/message.dart';
import '../services/claude_service.dart';
import '../services/chat_store.dart';
import '../services/tts_service.dart';
import '../services/stt_service.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/media_bottom_sheet.dart';
import '../widgets/musician_card.dart';

class ChatScreen extends StatefulWidget {
  final Musician musician;

  const ChatScreen({super.key, required this.musician});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ClaudeService _claudeService = ClaudeService();
  final TtsService _tts = TtsService();
  final SttService _stt = SttService();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isSending = false;
  bool _isListening = false;
  static const _uuid = Uuid();

  // 预设问题（快捷按钮）
  List<String> get _quickQuestions => [
        '你好，你是谁？',
        '你最喜欢的作品是什么？',
        '你小时候怎么学音乐的？',
        '有什么有趣的故事？',
        '你有什么想对我说的？',
      ];

  @override
  void initState() {
    super.initState();
    _tts.init();
    final saved = ChatStore.getHistory(widget.musician.id);
    if (saved.isNotEmpty) {
      _messages.addAll(saved);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } else {
      _addGreeting();
    }
  }

  void _addGreeting() {
    final greeting = ChatMessage(
      id: _uuid.v4(),
      content: widget.musician.greeting,
      role: MessageRole.assistant,
      timestamp: DateTime.now(),
    );
    setState(() => _messages.add(greeting));
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stt.stop();
      setState(() => _isListening = false);
      return;
    }
    final ok = await _stt.init();
    if (!ok) return;
    setState(() => _isListening = true);
    await _stt.startListening(
      onResult: (text) {
        if (text.isNotEmpty) {
          _sendMessage(text);
        }
      },
      onDone: () => setState(() => _isListening = false),
    );
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty || _isSending) return;
    await _tts.stop();

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      content: text.trim(),
      role: MessageRole.user,
      timestamp: DateTime.now(),
    );

    final loadingMsg = ChatMessage(
      id: _uuid.v4(),
      content: '',
      role: MessageRole.assistant,
      timestamp: DateTime.now(),
      isLoading: true,
    );

    // Snapshot history BEFORE adding the new user message
    final history = List<ChatMessage>.of(_messages);

    setState(() {
      _messages.add(userMsg);
      _messages.add(loadingMsg);
      _isSending = true;
    });
    _inputCtrl.clear();
    _scrollToBottom();

    try {
      String accumulated = '';
      await for (final chunk in _claudeService.sendMessageStream(
        musician: widget.musician,
        userMessage: text.trim(),
        history: history,
      )) {
        accumulated += chunk;
        final idx = _messages.indexWhere((m) => m.id == loadingMsg.id);
        if (idx != -1) {
          setState(() {
            _messages[idx] = ChatMessage(
              id: loadingMsg.id,
              content: accumulated,
              role: MessageRole.assistant,
              timestamp: DateTime.now(),
            );
          });
        }
        _scrollToBottom();
      }
      setState(() => _isSending = false);
      ChatStore.saveHistory(widget.musician.id, _messages);
    } catch (e) {
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == loadingMsg.id);
        if (idx != -1) {
          _messages[idx] = ChatMessage(
            id: loadingMsg.id,
            content: '哎呀，我好像遇到了一点麻烦，请稍后再试试吧~ 😅\n(${e.toString()})',
            role: MessageRole.assistant,
            timestamp: DateTime.now(),
          );
        }
        _isSending = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _tts.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(child: _buildMessageList()),
          _buildQuickQuestions(),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: widget.musician.color,
      foregroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          MusicianAvatar(musician: widget.musician, size: 38),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.musician.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                widget.musician.era,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: '音乐欣赏',
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.music_note, size: 18, color: Colors.white),
          ),
          onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => MediaBottomSheet(musician: widget.musician),
            );
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: _messages.length,
      itemBuilder: (_, index) => ChatBubble(
        message: _messages[index],
        musicianColor: widget.musician.color,
        musician: widget.musician,
      ),
    );
  }

  Widget _buildQuickQuestions() {
    return Container(
      height: 44,
      color: Colors.white,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _quickQuestions.length,
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => _sendMessage(_quickQuestions[i]),
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: widget.musician.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: widget.musician.color.withOpacity(0.3),
              ),
            ),
            child: Center(
              child: Text(
                _quickQuestions[i],
                style: TextStyle(
                  fontSize: 12,
                  color: widget.musician.color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 麦克风按钮
          GestureDetector(
            onTap: _toggleListening,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _isListening
                    ? Colors.red
                    : widget.musician.color.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isListening ? Icons.stop : Icons.mic,
                color: _isListening ? Colors.white : widget.musician.color,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _inputCtrl,
                maxLines: null,
                decoration: InputDecoration(
                  hintText: _isListening
                      ? '正在聆听...'
                      : '问问${widget.musician.name}...',
                  hintStyle: TextStyle(
                    color: _isListening ? Colors.red : const Color(0xFFBDBDBD),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                onSubmitted: _sendMessage,
                textInputAction: TextInputAction.send,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _sendMessage(_inputCtrl.text),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _isSending ? Colors.grey : widget.musician.color,
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                    )
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
