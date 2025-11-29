import 'package:speech_to_text/speech_to_text.dart' as stt;

class SpeechManager {
  SpeechManager._();
  static final SpeechManager I = SpeechManager._();
  final stt.SpeechToText speech = stt.SpeechToText();
}