import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/message.dart';
import '../models/musician.dart';
import '../services/tts_service.dart';
import 'musician_card.dart';

class ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final Color musicianColor;
  final Musician musician;

  const ChatBubble({
    super.key,
    required this.message,
    required this.musicianColor,
    required this.musician,
  });

  bool get _isUser => message.role == MessageRole.user;

  void _copyToClipboard(BuildContext context) {
    Clipboard.setData(ClipboardData(text: message.content));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已复制到剪贴板'),
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        mainAxisAlignment:
            _isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!_isUser) ...[
            _buildAvatar(),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _isUser
                    ? const Color(0xFF2196F3)
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(_isUser ? 18 : 4),
                  bottomRight: Radius.circular(_isUser ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: message.isLoading
                  ? _buildLoadingIndicator()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onLongPress: () => _copyToClipboard(context),
                          child: Text(
                            message.content,
                            style: TextStyle(
                              color: _isUser
                                  ? Colors.white
                                  : const Color(0xFF2C2C2C),
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                        ),
                        if (!_isUser) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ValueListenableBuilder<String?>(
                              valueListenable: TtsService().playingText,
                              builder: (context, playing, _) {
                                final isPlaying = playing == message.content;
                                return GestureDetector(
                                  onTap: () {
                                    if (isPlaying) {
                                      TtsService().stop();
                                    } else {
                                      TtsService().speakAs(message.content, musician);
                                    }
                                  },
                                  child: Icon(
                                    isPlaying ? Icons.stop_circle : Icons.volume_up,
                                    size: 16,
                                    color: isPlaying
                                        ? musicianColor
                                        : musicianColor.withOpacity(0.5),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          if (_isUser) ...[
            const SizedBox(width: 8),
            _buildUserAvatar(),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    return MusicianAvatar(musician: musician, size: 36);
  }

  Widget _buildUserAvatar() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: const Color(0xFF2196F3).withOpacity(0.15),
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: Icon(Icons.person, size: 20, color: Color(0xFF2196F3)),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) => _Dot(index: i)),
    );
  }
}

class _Dot extends StatefulWidget {
  final int index;
  const _Dot({required this.index});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _anim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    Future.delayed(Duration(milliseconds: widget.index * 150), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: 8,
        height: 8,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: Color.lerp(
            const Color(0xFFBDBDBD),
            const Color(0xFF757575),
            _anim.value,
          ),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
