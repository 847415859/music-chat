import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/musician.dart';

class KnowledgeService {
  static final KnowledgeService _instance = KnowledgeService._internal();
  factory KnowledgeService() => _instance;
  KnowledgeService._internal();

  final Map<String, Musician> _cache = {};

  static const List<String> musicianIds = [
    'beethoven',
    'mozart',
    'chopin',
    'bach',
    'handel',
    'vivaldi',
    'haydn',
    'tchaikovsky',
    'liszt',
    'schubert',
    'schumann',
    'weber',
    'rstrauss',
    'debussy',
    'ravel',
    'bizet',
    'verdi',
    'jstrauss_sr',
    'jstrauss_jr',
  ];

  Future<Musician> loadMusician(String id) async {
    if (_cache.containsKey(id)) return _cache[id]!;

    final jsonStr = await rootBundle
        .loadString('assets/data/musicians/$id.json');
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    final musician = Musician.fromJson(json);
    _cache[id] = musician;
    return musician;
  }

  Future<List<Musician>> loadAllMusicians() async {
    final musicians = <Musician>[];
    for (final id in musicianIds) {
      musicians.add(await loadMusician(id));
    }
    return musicians;
  }

  /// RAG: 根据学生问题检索相关知识片段，返回注入system prompt的上下文
  String retrieveContext(Musician musician, String question) {
    final q = question.toLowerCase();
    final buffer = StringBuffer();

    // 基础信息始终包含
    buffer.writeln('【基本信息】');
    buffer.writeln('全名：${musician.fullName}');
    buffer.writeln('生卒：${musician.born} ~ ${musician.died}，${musician.birthplace}');
    buffer.writeln('时代：${musician.era}');
    buffer.writeln('主要乐器：${musician.instrument}');
    buffer.writeln();

    // 检查是否问到生平/简介
    final bioKeywords = ['是谁', '介绍', '你是', '生平', '经历', '故事', '小时候', '出生', '长大', '去世', '死'];
    if (bioKeywords.any((k) => q.contains(k))) {
      buffer.writeln('【我的故事】');
      buffer.writeln(musician.biographySimple);
      buffer.writeln();
    }

    // 检查是否问到作品
    final workKeywords = ['作品', '曲子', '音乐', '写了', '创作', '代表作', '名曲', '歌曲', '交响'];
    final matchedWorks = <FamousWork>[];

    // 先尝试匹配具体作品名
    for (final work in musician.famousWorks) {
      if (q.contains(work.title.toLowerCase()) ||
          work.title.toLowerCase().contains(q)) {
        matchedWorks.add(work);
      }
    }

    // 若没有精确匹配，且问题包含作品相关关键词，返回全部
    if (matchedWorks.isEmpty &&
        workKeywords.any((k) => q.contains(k))) {
      matchedWorks.addAll(musician.famousWorks);
    }

    if (matchedWorks.isNotEmpty) {
      buffer.writeln('【代表作品】');
      for (final work in matchedWorks.take(3)) {
        buffer.writeln('《${work.title}》(${work.year}年)：${work.description}');
      }
      buffer.writeln();
    }

    // 检查是否问到趣事
    final funKeywords = ['有趣', '趣事', '好玩', '特别', '奇怪', '秘密', '习惯', '故事'];
    if (funKeywords.any((k) => q.contains(k))) {
      buffer.writeln('【有趣的事情】');
      for (final fact in musician.funFacts.take(3)) {
        buffer.writeln('• $fact');
      }
      buffer.writeln();
    }

    // 关键词匹配（确保总有内容）
    bool hasKeywordMatch = false;
    for (final kw in musician.keywords) {
      if (q.contains(kw)) {
        hasKeywordMatch = true;
        break;
      }
    }

    // 若以上都没有匹配，提供基础介绍
    if (buffer.length < 100 || (!hasKeywordMatch && matchedWorks.isEmpty)) {
      buffer.writeln('【关于我】');
      buffer.writeln(musician.biographySimple);
    }

    return buffer.toString().trim();
  }
}
