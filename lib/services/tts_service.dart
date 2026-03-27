import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/musician.dart';

/// 每位音乐家的 TTS 配置：语言区域 + 音调 + 语速
class _TtsProfile {
  final String locale;
  final double pitch;
  final double speechRate;

  const _TtsProfile({
    required this.locale,
    required this.pitch,
    required this.speechRate,
  });
}

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;

  /// 当前正在朗读的消息内容，null 表示未播放
  final ValueNotifier<String?> playingText = ValueNotifier(null);

  // ─── 国籍 → (pitch + speechRate) 映射 ────────────────────────────────
  // pitch 范围拉开到 0.65–1.10，同时用语速进一步区分人物气质：
  //   俄国：低沉厚重，语速慢（柴科夫斯基多愁善感）
  //   德国：严肃稳重，语速适中（贝多芬、巴赫、舒曼）
  //   英裔德：正式庄重（亨德尔）
  //   波兰：细腻诗意，语速偏慢（肖邦）
  //   匈牙利：激情奔放，语速快（李斯特）
  //   奥地利：活泼灵动，语速稍快（莫扎特、海顿、舒伯特）
  //   法国：优雅从容（德彪西、拉威尔、比才）
  //   意大利：热情明亮，语速最快（维瓦尔第、威尔第）
  static const _nationalityProfiles = <String, _TtsProfile>{
    '俄国':         _TtsProfile(locale: 'zh-CN', pitch: 0.65, speechRate: 0.85),
    '德国':         _TtsProfile(locale: 'zh-CN', pitch: 0.72, speechRate: 0.90),
    '英国（德裔）': _TtsProfile(locale: 'zh-CN', pitch: 0.76, speechRate: 0.90),
    '波兰':         _TtsProfile(locale: 'zh-CN', pitch: 0.83, speechRate: 0.85),
    '匈牙利':       _TtsProfile(locale: 'zh-CN', pitch: 0.80, speechRate: 1.08),
    '奥地利':       _TtsProfile(locale: 'zh-CN', pitch: 0.88, speechRate: 1.05),
    '法国':         _TtsProfile(locale: 'zh-CN', pitch: 0.96, speechRate: 0.95),
    '意大利':       _TtsProfile(locale: 'zh-CN', pitch: 1.08, speechRate: 1.10),
  };

  static const _defaultProfile =
      _TtsProfile(locale: 'zh-CN', pitch: 0.85, speechRate: 1.0);

  _TtsProfile _profileFor(Musician musician) =>
      _nationalityProfiles[musician.nationality] ?? _defaultProfile;

  Future<void> _applyProfile(_TtsProfile profile) async {
    await _tts.setLanguage(profile.locale);
    await _tts.setPitch(profile.pitch);
    await _tts.setSpeechRate(profile.speechRate);
    await _tts.setVolume(1.0);
  }

  Future<void> _ensureHandlers() async {
    _tts.setStartHandler(() => _isSpeaking = true);
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      playingText.value = null;
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      playingText.value = null;
    });
    _tts.setErrorHandler((_) {
      _isSpeaking = false;
      playingText.value = null;
    });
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
    playingText.value = text;
    await _tts.speak(text);
  }

  Future<void> stop() async {
    if (_isSpeaking) {
      await _tts.stop();
      _isSpeaking = false;
    }
    playingText.value = null;
  }

  bool get isSpeaking => _isSpeaking;
}
