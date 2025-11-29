/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as sttres;
import 'package:flutter_tts/flutter_tts.dart';

import '../services/chat_service.dart';
import '../widgets/hologram_view.dart';

class PreviewPage extends StatefulWidget {
  final ImageProvider image;
  const PreviewPage({super.key, required this.image});

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> with WidgetsBindingObserver {
  final TextEditingController _ctrl = TextEditingController();
  late stt.SpeechToText _speech;
  final FlutterTts _tts = FlutterTts();

  bool _engineReady = false;
  bool _isListening = false;
  bool _captureActive = false;

  String? _localeId;

  static const String _hotword = 'oye neura';
  static const String _stopWord = 'terminar';
  static const String _askWord = 'preguntar';
  static const String _altAskWord = 'generar';

  final StringBuffer _buffer = StringBuffer();
  Timer? _silenceTimer;

  DateTime _lastHotwordAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastAskAt = DateTime.fromMillisecondsSinceEpoch(0);

  final GlobalKey<_AskButtonState> _btnKey = GlobalKey<_AskButtonState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _speech = stt.SpeechToText();

    debugPrint("PREVIEW: initState()");

    _initAll();

    _tts.setLanguage("es-ES");
    _tts.setPitch(1.15);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Future.delayed(Duration(milliseconds: 200), () {
      if (mounted) _ensureListening();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _silenceTimer?.cancel();
    _ctrl.dispose();

    debugPrint("PREVIEW: dispose() -> STOP MIC");
    _speech.stop();

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint("PREVIEW: Lifecycle state -> $state");

    if (state == AppLifecycleState.resumed) {
      _ensureListening();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      debugPrint("PREVIEW: Paused -> STOP MIC");
      _speech.stop();
      _isListening = false;
    }
  }

  Future<void> _initAll() async {
    if (_speech.isListening) {
      debugPrint("PREVIEW: Cancelling existing listening");
      _speech.cancel();
      await Future.delayed(const Duration(milliseconds: 100));
    }

    debugPrint("PREVIEW: Initializing SpeechToText...");

    _engineReady = await _speech.initialize(
      onStatus: _onStatus,
      onError: (e) => debugPrint("PREVIEW: STT ERROR => $e"),
    );

    debugPrint("PREVIEW: Engine ready? => $_engineReady");

    if (!_engineReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Permiso de micrófono denegado o no disponible"),
          ),
        );
      }
      return;
    }

    try {
      final sys = await _speech.systemLocale();
      _localeId = sys?.localeId ?? "es_ES";
    } catch (_) {
      _localeId = "es_ES";
    }

    debugPrint("PREVIEW: Locale => $_localeId");

    _ensureListening();
  }

  void _onStatus(String status) {
    debugPrint("PREVIEW: onStatus => $status");

    _isListening = status.contains("listening");

    if (status.contains("notListening") && _engineReady) {
      Future.delayed(const Duration(milliseconds: 80), _ensureListening);
    }

    if (mounted) setState(() {});
  }

  Future<void> _ensureListening() async {
    if (!_engineReady) {
      debugPrint("PREVIEW: Cannot listen, engine not ready");
      return;
    }

    if (_speech.isListening) {
      debugPrint("PREVIEW: Already listening");
      return;
    }

    debugPrint("PREVIEW: Starting listen()...");

    try {
      await _speech.listen(
        partialResults: true,
        localeId: _localeId,
        onResult: _onSpeechResult,
        listenMode: stt.ListenMode.dictation,
        listenFor: const Duration(hours: 1),
        pauseFor: const Duration(minutes: 5),
      );
    } catch (e) {
      debugPrint("PREVIEW: Listen error => $e");
    }
  }

  String _normalize(String s) {
    final lower = s.toLowerCase();
    return lower
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  bool _containsWord(String haystack, String needle) {
    final h = _normalize(haystack);
    final n = _normalize(needle);
    final reg = RegExp(
      r'(?:^|\s|[^\w])' + RegExp.escape(n) + r'(?:$|\s|[^\w])',
    );
    return reg.hasMatch(h);
  }

  String _removeWord(String text, String word) {
    final pattern = RegExp(
      r'(^|\s|[^\w])' + RegExp.escape(word) + r'(?=$|\s|[^\w])',
      caseSensitive: false,
    );
    return text.replaceAll(pattern, " ").replaceAll(RegExp(r'\s+'), " ").trim();
  }

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    if (_captureActive) {
      _silenceTimer = Timer(const Duration(seconds: 3), () {
        if (_buffer.isNotEmpty) _ctrl.text = _buffer.toString().trim();
      });
    }
  }

  Future<void> _onSpeechResult(sttres.SpeechRecognitionResult r) async {
    final raw = r.recognizedWords.trim();

    debugPrint("PREVIEW: Heard => \"$raw\" | final=${r.finalResult}");

    if (raw.isEmpty) return;

    final text = _normalize(raw);
    final now = DateTime.now();

    if (_containsWord(text, _hotword)) {
      debugPrint("PREVIEW: HOTWORD detected!");
      if (now.difference(_lastHotwordAt).inMilliseconds >= 900) {
        _lastHotwordAt = now;
        _captureActive = true;
        _buffer.clear();
        _ctrl.clear();
        if (mounted) setState(() {});
      }
      return;
    }

    if (_containsWord(text, "limpiar") && r.finalResult) {
      debugPrint("PREVIEW: Command LIMPIAR");
      _buffer.clear();
      _ctrl.clear();
      _captureActive = false;
      if (mounted) setState(() {});
      return;
    }

    final bool saidAsk =
        _containsWord(text, _askWord) || _containsWord(text, _altAskWord);

    if (saidAsk && r.finalResult) {
      debugPrint("PREVIEW: Command PREGUNTAR detected");
      if (now.difference(_lastAskAt).inMilliseconds >= 900) {
        _lastAskAt = now;
        debugPrint("PREVIEW: Executing AskButton...");
        _btnKey.currentState?.simulatePress();
      }
      return;
    }

    if (!_captureActive) {
      debugPrint("PREVIEW: Ignoring speech (not in capture mode)");
      return;
    }

    String work = raw;

    if (_containsWord(text, _stopWord)) {
      debugPrint("PREVIEW: STOP WORD detected");
      if (!r.finalResult) return;

      work = _removeWord(work, _stopWord);

      if (work.isNotEmpty) {
        _buffer.writeln(work);
      }

      final finalPromptVisible = _buffer.toString().trim();
      _ctrl.text = finalPromptVisible;

      _captureActive = false;
      if (mounted) setState(() {});
      return;
    }

    if (r.finalResult) {
      debugPrint("PREVIEW: FINAL RESULT => $work");
      _buffer.writeln(work);
      _ctrl.text = _buffer.toString().trim();
    } else {
      debugPrint("PREVIEW: PARTIAL => $work");
      final preview = (_buffer.toString() + " " + work).trim();
      _ctrl.text = preview;
    }

    _resetSilenceTimer();
  }

  Future<void> _toggleManualMic() async {
    _captureActive = !_captureActive;

    debugPrint("PREVIEW: Manual mic toggled => active=$_captureActive");

    if (!_speech.isListening) _ensureListening();
    if (!_captureActive) _buffer.clear();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: true,
              child: HologramView(image: widget.image),
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Neura - Pregunta al holograma',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              minLines: 3,
                              maxLines: 6,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                              decoration: const InputDecoration(
                                hintText:
                                'Di “oye neura…”, luego tu pregunta, “terminar”, “limpiar” o “preguntar”.',
                                hintStyle: TextStyle(color: Color(0xFF8E8E93)),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.all(16),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              _captureActive ? Icons.mic : Icons.mic_none,
                              color: _captureActive
                                  ? Colors.redAccent
                                  : Colors.white70,
                            ),
                            onPressed: _toggleManualMic,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AskButton(
                      key: _btnKey,
                      textController: _ctrl,
                      tts: _tts,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _captureActive
                          ? 'Dictando… di “terminar” para cerrar, o “preguntar” para enviar tu pregunta.'
                          : 'Modo hotword activo. Di “oye neura” para empezar.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AskButton extends StatefulWidget {
  final TextEditingController textController;
  final FlutterTts tts;

  const AskButton({
    super.key,
    required this.textController,
    required this.tts,
  });

  @override
  State<AskButton> createState() => _AskButtonState();
}

class _AskButtonState extends State<AskButton> {
  bool _loading = false;

  void simulatePress() {
    debugPrint("PREVIEW: simulatePress() called");
    if (!_loading) _handlePress();
  }

  Future<void> _handlePress() async {
    final baseText = widget.textController.text.trim();

    debugPrint("PREVIEW: Performing Ask => \"$baseText\"");

    if (baseText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Di o escribe una pregunta primero.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      await widget.tts.speak("Procesando tu pregunta...");

      final respuesta = await ChatService.askNeura(baseText);

      await widget.tts.speak(respuesta);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(respuesta)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error al preguntar: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const accentBlue = Color(0xFF007AFF);

    return SizedBox(
      height: 54,
      child: TextButton(
        onPressed: _loading ? null : _handlePress,
        style: TextButton.styleFrom(
          backgroundColor:
          _loading ? accentBlue.withOpacity(0.5) : accentBlue,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: _loading
            ? const CupertinoActivityIndicator(color: Colors.white)
            : const Text("Preguntar"),
      ),
    );
  }
}*/

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as sttres;
import 'package:flutter_tts/flutter_tts.dart';

import '../services/chat_service.dart';
import '../services/speech_manager.dart';
import '../widgets/hologram_view.dart';

class PreviewPage extends StatefulWidget {
  final ImageProvider image;
  const PreviewPage({super.key, required this.image});

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> with WidgetsBindingObserver {
  final TextEditingController _ctrl = TextEditingController();
  final stt.SpeechToText _speech = SpeechManager.I.speech;
  final FlutterTts _tts = FlutterTts();

  bool _engineReady = false;
  bool _captureActive = false;

  String? _localeId;

  static const String _hotword = 'oye neura';
  static const String _stopWord = 'terminar';
  static const String _askWord = 'preguntar';
  static const String _altAskWord = 'generar';

  final StringBuffer _buffer = StringBuffer();
  Timer? _silenceTimer;
  Timer? _keepAliveTimer;

  DateTime _lastHotwordAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastAskAt = DateTime.fromMillisecondsSinceEpoch(0);

  final GlobalKey<_AskButtonState> _btnKey = GlobalKey<_AskButtonState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _initAll();

    _tts.setLanguage("es-ES");
    _tts.setPitch(1.15);

    _keepAliveTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      if (_engineReady && !_speech.isListening) {
        _ensureListening();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _silenceTimer?.cancel();
    _keepAliveTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_engineReady && !_speech.isListening) {
        _ensureListening();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      try {
        _speech.stop();
      } catch (_) {}
    }
  }

  Future<void> _initAll() async {
    if (!_engineReady) {
      _engineReady = await _speech.initialize(
        onError: (e) {},
      );
    }

    if (!_engineReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Permiso de micrófono denegado o no disponible"),
          ),
        );
      }
      return;
    }

    try {
      final sys = await _speech.systemLocale();
      _localeId = sys?.localeId ?? "es_ES";
    } catch (_) {
      _localeId = "es_ES";
    }

    _ensureListening();
  }

  Future<void> _ensureListening() async {
    if (!_engineReady) return;
    if (_speech.isListening) return;

    try {
      await _speech.listen(
        partialResults: true,
        localeId: _localeId,
        onResult: _onSpeechResult,
        listenMode: stt.ListenMode.dictation,
        listenFor: const Duration(hours: 1),
        pauseFor: const Duration(minutes: 10),
      );
    } catch (_) {}
  }

  String _normalize(String s) {
    final lower = s.toLowerCase();
    return lower
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  bool _containsWord(String haystack, String needle) {
    final h = _normalize(haystack);
    final n = _normalize(needle);
    final reg = RegExp(
      r'(?:^|\s|[^\w])' + RegExp.escape(n) + r'(?:$|\s|[^\w])',
    );
    return reg.hasMatch(h);
  }

  String _removeWord(String text, String word) {
    final pattern = RegExp(
      r'(^|\s|[^\w])' + RegExp.escape(word) + r'(?=$|\s|[^\w])',
      caseSensitive: false,
    );
    return text.replaceAll(pattern, " ").replaceAll(RegExp(r'\s+'), " ").trim();
  }

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    if (_captureActive) {
      _silenceTimer = Timer(const Duration(seconds: 3), () {
        if (_buffer.isNotEmpty) _ctrl.text = _buffer.toString().trim();
      });
    }
  }

  Future<void> _onSpeechResult(sttres.SpeechRecognitionResult r) async {
    final raw = r.recognizedWords.trim();

    if (raw.isEmpty) return;

    final text = _normalize(raw);
    final now = DateTime.now();

    if (_containsWord(text, _hotword)) {
      if (now.difference(_lastHotwordAt).inMilliseconds >= 900) {
        _lastHotwordAt = now;
        _captureActive = true;
        _buffer.clear();
        _ctrl.clear();
        if (mounted) setState(() {});
      }
      return;
    }

    if (_containsWord(text, "limpiar") && r.finalResult) {
      _buffer.clear();
      _ctrl.clear();
      _captureActive = false;
      if (mounted) setState(() {});
      return;
    }

    final bool saidAsk =
        _containsWord(text, _askWord) || _containsWord(text, _altAskWord);

    if (saidAsk && r.finalResult) {
      if (now.difference(_lastAskAt).inMilliseconds >= 900) {
        _lastAskAt = now;
        _btnKey.currentState?.simulatePress();
      }
      return;
    }

    if (!_captureActive) {
      return;
    }

    String work = raw;

    if (_containsWord(text, _stopWord)) {
      if (!r.finalResult) return;

      work = _removeWord(work, _stopWord);

      if (work.isNotEmpty) {
        _buffer.writeln(work);
      }

      final finalPromptVisible = _buffer.toString().trim();
      _ctrl.text = finalPromptVisible;

      _captureActive = false;
      if (mounted) setState(() {});
      return;
    }

    if (r.finalResult) {
      _buffer.writeln(work);
      _ctrl.text = _buffer.toString().trim();
    } else {
      final preview = (_buffer.toString() + " " + work).trim();
      _ctrl.text = preview;
    }

    _resetSilenceTimer();
  }

  Future<void> _toggleManualMic() async {
    _captureActive = !_captureActive;

    if (!_speech.isListening) _ensureListening();
    if (!_captureActive) _buffer.clear();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: true,
              child: HologramView(image: widget.image),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Neura - Pregunta al holograma',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              minLines: 3,
                              maxLines: 6,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                              decoration: const InputDecoration(
                                hintText:
                                'Di “oye neura…”, luego tu pregunta, “terminar”, “limpiar” o “preguntar”.',
                                hintStyle: TextStyle(color: Color(0xFF8E8E93)),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.all(16),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              _captureActive ? Icons.mic : Icons.mic_none,
                              color: _captureActive
                                  ? Colors.redAccent
                                  : Colors.white70,
                            ),
                            onPressed: _toggleManualMic,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AskButton(
                      key: _btnKey,
                      textController: _ctrl,
                      tts: _tts,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _captureActive
                          ? 'Dictando… di “terminar” para cerrar, o “preguntar” para enviar tu pregunta.'
                          : 'Modo hotword activo. Di “oye neura” para empezar.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AskButton extends StatefulWidget {
  final TextEditingController textController;
  final FlutterTts tts;

  const AskButton({
    super.key,
    required this.textController,
    required this.tts,
  });

  @override
  State<AskButton> createState() => _AskButtonState();
}

class _AskButtonState extends State<AskButton> {
  bool _loading = false;

  void simulatePress() {
    if (!_loading) _handlePress();
  }

  Future<void> _handlePress() async {
    final baseText = widget.textController.text.trim();

    if (baseText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Di o escribe una pregunta primero.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      await widget.tts.speak("Procesando tu pregunta...");

      final respuesta = await ChatService.askNeura(baseText);

      await widget.tts.speak(respuesta);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(respuesta)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error al preguntar: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const accentBlue = Color(0xFF007AFF);

    return SizedBox(
      height: 54,
      child: TextButton(
        onPressed: _loading ? null : _handlePress,
        style: TextButton.styleFrom(
          backgroundColor:
          _loading ? accentBlue.withOpacity(0.5) : accentBlue,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: _loading
            ? const CupertinoActivityIndicator(color: Colors.white)
            : const Text("Preguntar"),
      ),
    );
  }
}