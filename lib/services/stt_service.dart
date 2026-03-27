import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';

class SttInitResult {
  final bool success;
  final String? errorMessage;
  const SttInitResult({required this.success, this.errorMessage});
}

class SttService {
  static final SttService _instance = SttService._internal();
  factory SttService() => _instance;
  SttService._internal();

  final SpeechToText _stt = SpeechToText();
  bool _available = false;
  void Function()? _onStatusDone;

  // ─── 初始化 ────────────────────────────────────────────────────────────────
  Future<SttInitResult> init() async {
    if (_available) return const SttInitResult(success: true);

    final status = await Permission.microphone.request();
    if (status.isPermanentlyDenied) {
      return const SttInitResult(
        success: false,
        errorMessage: '麦克风权限被永久拒绝，请到系统设置中手动开启',
      );
    }
    if (!status.isGranted) {
      return const SttInitResult(
        success: false,
        errorMessage: '需要麦克风权限才能使用语音输入',
      );
    }

    _available = await _stt.initialize(
      onError: (error) {
        debugPrint('[STT] error: ${error.errorMsg}');
        _available = false;
        _fireDone();
      },
      onStatus: (status) {
        debugPrint('[STT] status: $status');
        // 引擎真正停止时（无论有无识别结果）都通知调用方结束
        if (status == 'done' || status == 'notListening') {
          _fireDone();
        }
      },
      debugLogging: kDebugMode,
    );

    if (!_available) {
      return const SttInitResult(
        success: false,
        errorMessage: '该设备暂不支持语音识别，请确认已安装语音识别服务',
      );
    }
    return const SttInitResult(success: true);
  }

  void _fireDone() {
    final cb = _onStatusDone;
    _onStatusDone = null;
    cb?.call();
  }

  // ─── 开始监听 ──────────────────────────────────────────────────────────────
  /// [onResult]      ：识别到文字时回调（partial + final 都会触发）
  /// [onDone]        ：识别结束时回调（无论是否有结果）
  /// [onSoundLevel]  ：麦克风音量变化回调（-2 ~ 10 dB），可用于动画
  Future<void> startListening({
    required void Function(String text) onResult,
    required void Function() onDone,
    void Function(double level)? onSoundLevel,
  }) async {
    if (!_available) return;

    _onStatusDone = onDone;

    // ⚠️ 不指定 localeId：让 Android 用 Locale.getDefault()
    //    国产手机默认语言是中文，这比手动指定 zh_CN 更可靠；
    //    手动指定的字符串（zh_CN / zh-CN / cmn-Hans-CN）因设备厂商实现不同
    //    而格式各异，极易匹配失败后降级到英文。
    //
    // ⚠️ 不指定 listenMode：部分国产 Android 不支持 dictation 模式，
    //    会导致引擎静默失败。
    await _stt.listen(
      onResult: (result) {
        // 每条结果（包括 partial）都回调，让文字实时出现
        if (result.recognizedWords.isNotEmpty) {
          onResult(result.recognizedWords);
        }
        if (result.finalResult) {
          _fireDone();
        }
      },
      onSoundLevelChange: onSoundLevel,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(cancelOnError: true),
    );
  }

  Future<void> stop() async {
    _onStatusDone = null;
    await _stt.stop();
  }

  void reset() {
    _available = false;
    _onStatusDone = null;
  }

  bool get isListening => _stt.isListening;
  bool get isAvailable => _available;
}
