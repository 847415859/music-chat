import 'package:flutter/material.dart';
import '../models/musician.dart';

class MusicianCard extends StatelessWidget {
  final Musician musician;
  final VoidCallback onTap;
  final bool hasChatted;

  const MusicianCard({
    super.key,
    required this.musician,
    required this.onTap,
    this.hasChatted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              musician.color,
              musician.color.withOpacity(0.7),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: musician.color.withOpacity(0.4),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              // 背景装饰音符
              Positioned(
                right: -10,
                top: -10,
                child: Text(
                  '♪',
                  style: TextStyle(
                    fontSize: 80,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              Positioned(
                left: -5,
                bottom: -5,
                child: Text(
                  '♫',
                  style: TextStyle(
                    fontSize: 60,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
              // 已聊过徽章
              if (hasChatted)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble,
                            size: 9, color: Color(0xFF43A047)),
                        SizedBox(width: 3),
                        Text(
                          '已聊过',
                          style: TextStyle(
                            fontSize: 9,
                            color: Color(0xFF43A047),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // 主要内容
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 头像（照片或 emoji）
                    _MusicianAvatar(musician: musician, size: 72),
                    const SizedBox(height: 10),
                    // 音乐家姓名
                    Text(
                      musician.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // 时代标签
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        musician.era,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 一句简介
                    Text(
                      musician.tagline,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 12,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    // 开始对话按钮
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '开始对话',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_ios,
                                color: Colors.white,
                                size: 10,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 可复用的音乐家头像组件：有照片则显示照片，否则显示 emoji
class _MusicianAvatar extends StatelessWidget {
  final Musician musician;
  final double size;

  const _MusicianAvatar({required this.musician, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(0.15),
        border: Border.all(color: Colors.white.withOpacity(0.4), width: 2),
      ),
      child: ClipOval(
        child: musician.photo != null
            ? Image.asset(
                musician.photo!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _emojiCenter(size),
              )
            : _emojiCenter(size),
      ),
    );
  }

  Widget _emojiCenter(double size) {
    return Center(
      child: Text(
        musician.emoji,
        style: TextStyle(fontSize: size * 0.44),
      ),
    );
  }
}

/// 公开版本，供 ChatScreen 等其他 widget 使用
class MusicianAvatar extends StatelessWidget {
  final Musician musician;
  final double size;

  const MusicianAvatar({
    super.key,
    required this.musician,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(0.2),
        border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
      ),
      child: ClipOval(
        child: musician.photo != null
            ? Image.asset(
                musician.photo!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    musician.emoji,
                    style: TextStyle(fontSize: size * 0.5),
                  ),
                ),
              )
            : Center(
                child: Text(
                  musician.emoji,
                  style: TextStyle(fontSize: size * 0.5),
                ),
              ),
      ),
    );
  }
}
