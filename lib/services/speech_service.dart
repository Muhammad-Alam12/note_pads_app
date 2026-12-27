import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Speech-to-text dictation used by notes, documents and voice notes.
class SpeechService {
  static final SpeechToText _stt = SpeechToText();
  static bool _available = false;

  static bool get isListening => _stt.isListening;

  /// Language for dictation, e.g. 'ur_PK' or 'en_US'; null = phone default.
  static String? defaultLocale;

  static Future<bool> init() async {
    if (_available) return true;
    try {
      _available = await _stt.initialize(onError: (e) => debugPrint('stt: $e'));
    } catch (e) {
      debugPrint('stt init: $e');
      _available = false;
    }
    return _available;
  }

  /// Starts listening; [onText] receives the recognised words and whether
  /// the result is final.
  static Future<bool> listen(void Function(String text, bool isFinal) onText, {String? localeId}) async {
    if (!await init()) return false;
    await _stt.listen(
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
        localeId: localeId ?? defaultLocale,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(minutes: 2),
      ),
    );
    return true;
  }

  static Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  static Future<List<LocaleName>> locales() async {
    if (!await init()) return [];
    return _stt.locales();
  }
}
