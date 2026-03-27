import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/musician.dart';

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
  bool _isInitialized = false;

  /// 当前正在朗读的消息内容，null 表示未播放
  final ValueNotifier<String?> playingText = ValueNotifier(null);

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

  // ─── 初始化 ────────────────────────────────────────────────────────────────
  Future<void> init() async {
    if (_isInitialized) return;

    // awaitSpeakCompletion(false)：非阻塞模式，必须在 Android 上显式调用
    // 否则某些设备的 TTS 引擎无法正常工作
    try {
      await _tts.awaitSpeakCompletion(false);
    } catch (_) {}

    await _setupHandlers();
    await _safeApplyProfile(_defaultProfile);
    _isInitialized = true;
  }

  // ─── Handlers ─────────────────────────────────────────────────────────────
  Future<void> _setupHandlers() async {
    _tts.setStartHandler(() {
      _isSpeaking = true;
    });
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

  // ─── 语言设置（安全版：检查设备是否支持，不支持则降级到系统默认） ──────────────
  Future<void> _safeApplyProfile(_TtsProfile profile) async {
    // 1. 检查 zh-CN 是否可用；若不可用，不强制设置（保留系统默认语言）
    try {
      final dynamic langs = await _tts.getLanguages;
      final List<String> available =
          (langs as List?)?.map((e) => e.toString()).toList() ?? [];
      if (available.isEmpty || available.contains(profile.locale)) {
        await _tts.setLanguage(profile.locale);
      }
      // 若 available 非空但不含 zh-CN，就不调用 setLanguage，
      // 让引擎用系统默认语言朗读中文（谷歌 TTS 支持多语言自动检测）
    } catch (_) {
      // setLanguage 抛异常时不阻塞后续步骤
    }

    // 2. pitch / rate / volume 不依赖语言，独立设置
    try {
      await _tts.setPitch(profile.pitch);
      await _tts.setSpeechRate(profile.speechRate);
      await _tts.setVolume(1.0);
    } catch (_) {}
  }

  // ─── 朗读 ──────────────────────────────────────────────────────────────────
  Future<void> speakAs(String text, Musician musician) async {
    if (!_isInitialized) await init();
    try {
      if (_isSpeaking) {
        await _tts.stop();
        _isSpeaking = false;
      }
      final profile = _profileFor(musician);
      await _safeApplyProfile(profile);
      _isSpeaking = true;
      playingText.value = text;
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[TTS] speakAs error: $e');
      _isSpeaking = false;
      playingText.value = null;
    }
  }

  Future<void> stop() async {
    try {
      if (_isSpeaking) {
        await _tts.stop();
        _isSpeaking = false;
      }
    } catch (_) {}
    playingText.value = null;
  }

  bool get isSpeaking => _isSpeaking;
}
