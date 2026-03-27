import 'package:flutter_tts/flutter_tts.dart';
import '../models/musician.dart';

/// 每位音乐家的 TTS 配置：语言区域 + 音调
class _TtsProfile {
  final String locale; // 对应音乐家母语的 TTS locale
  final double pitch; // 音调：< 1.0 偏低沉（男性），> 1.0 偏明亮

  const _TtsProfile({required this.locale, required this.pitch});
}

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;

  // ─── 国籍 → pitch 映射（locale 统一用 zh-CN 避免外语口音读中文）─────
  // pitch 根据「性别 × 国籍文化」确定，用于区分人物音色：
  //   所有当前音乐家均为男性 → pitch < 1.0
  //   德奥俄系：严谨/深沉 → 0.80~0.88
  //   法国系：优雅/明亮  → 0.92~0.95
  //   意大利系：歌唱/表情丰富 → 0.93~0.97
  //   斯拉夫/东欧系：厚重 → 0.83~0.88
  static const _nationalityProfiles = <String, _TtsProfile>{
    '德国': _TtsProfile(locale: 'zh-CN', pitch: 0.82),
    '奥地利': _TtsProfile(locale: 'zh-CN', pitch: 0.87),
    '法国': _TtsProfile(locale: 'zh-CN', pitch: 0.93),
    '意大利': _TtsProfile(locale: 'zh-CN', pitch: 0.95),
    '俄国': _TtsProfile(locale: 'zh-CN', pitch: 0.78),
    '匈牙利': _TtsProfile(locale: 'zh-CN', pitch: 0.85),
    '波兰': _TtsProfile(locale: 'zh-CN', pitch: 0.86),
    '英国（德裔）': _TtsProfile(locale: 'zh-CN', pitch: 0.88),
  };

  static const _defaultProfile = _TtsProfile(locale: 'zh-CN', pitch: 0.90);
  static const _speechRate = 1.0;

  _TtsProfile _profileFor(Musician musician) =>
      _nationalityProfiles[musician.nationality] ?? _defaultProfile;

  Future<void> _applyProfile(_TtsProfile profile) async {
    await _tts.setLanguage(profile.locale);
    await _tts.setPitch(profile.pitch);
    await _tts.setSpeechRate(_speechRate);
    await _tts.setVolume(1.0);
  }

  Future<void> _ensureHandlers() async {
    _tts.setStartHandler(() => _isSpeaking = true);
    _tts.setCompletionHandler(() => _isSpeaking = false);
    _tts.setCancelHandler(() => _isSpeaking = false);
    _tts.setErrorHandler((_) => _isSpeaking = false);
  }

  /// 用默认配置初始化（供 initState 提前暖机）
  Future<void> init() async {
    await _applyProfile(_defaultProfile);
    await _ensureHandlers();
  }

  /// 用匹配该音乐家的声音配置朗读
  Future<void> speakAs(String text, Musician musician) async {
    if (_isSpeaking) await _tts.stop();
    final profile = _profileFor(musician);
    await _applyProfile(profile);
    await _ensureHandlers();
    _isSpeaking = true;
    await _tts.speak(text);
  }

  /// 朗读（使用当前配置，不切换音乐家）
  Future<void> speak(String text) async {
    if (_isSpeaking) await _tts.stop();
    _isSpeaking = true;
    await _tts.speak(text);
  }

  Future<void> stop() async {
    if (_isSpeaking) {
      await _tts.stop();
      _isSpeaking = false;
    }
  }

  bool get isSpeaking => _isSpeaking;
}
