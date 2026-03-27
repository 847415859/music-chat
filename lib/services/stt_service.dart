import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';

class SttService {
  static final SttService _instance = SttService._internal();
  factory SttService() => _instance;
  SttService._internal();

  final SpeechToText _stt = SpeechToText();
  bool _available = false;

  Future<bool> init() async {
    if (_available) return true;
    final status = await Permission.microphone.request();
    if (!status.isGranted) return false;
    _available = await _stt.initialize(
      onError: (error) => _available = false,
    );
    return _available;
  }

  Future<void> startListening({
    required void Function(String text) onResult,
    required void Function() onDone,
  }) async {
    if (!_available) {
      _available = await init();
      if (!_available) return;
    }
    await _stt.listen(
      onResult: (result) {
        if (result.finalResult) {
          onResult(result.recognizedWords);
          onDone();
        }
      },
      localeId: 'zh_CN',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(cancelOnError: true),
    );
  }

  Future<void> stop() async {
    await _stt.stop();
  }

  bool get isListening => _stt.isListening;
  bool get isAvailable => _available;
}
