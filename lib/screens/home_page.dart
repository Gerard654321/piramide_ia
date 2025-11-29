/*import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as sttres;

import '../services/image_ai_service.dart';
import 'preview_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final TextEditingController _ctrl = TextEditingController();
  late stt.SpeechToText _speech;

  bool _engineReady = false;
  bool _isListening = false;
  bool _captureActive = false;

  String? _localeId;

  static const String _hotword = 'oye neura';
  static const String _stopWord = 'terminar';
  static const String _generateWord = 'generar';

  final StringBuffer _buffer = StringBuffer();
  Timer? _silenceTimer;

  DateTime _lastHotwordAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastGenerateAt = DateTime.fromMillisecondsSinceEpoch(0);

  final GlobalKey<_GenerateButtonState> _btnKey = GlobalKey<_GenerateButtonState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speech = stt.SpeechToText();
    _initAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _silenceTimer?.cancel();
    _ctrl.dispose();
    _speech.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ensureListening();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _speech.stop();
      _isListening = false;
    }
  }

  Future<void> _stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
      await Future.delayed(const Duration(milliseconds: 200));
      _isListening = false;
    }
  }

  Future<void> _initAll() async {
    _engineReady = await _speech.initialize(
      onStatus: _onStatus,
      onError: (e) {},
    );

    if (!_engineReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Permiso de micrófono denegado o no disponible")),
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

  void _onStatus(String status) {
    _isListening = status.contains("listening");

    if (status.contains("notListening") && _engineReady) {
      Future.delayed(const Duration(milliseconds: 80), _ensureListening);
    }

    if (mounted) setState(() {});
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
        pauseFor: const Duration(minutes: 5),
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
    final reg = RegExp(r'(?:^|\s|[^\w])' + RegExp.escape(n) + r'(?:$|\s|[^\w])');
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

    if (_containsWord(text, _generateWord) && r.finalResult) {
      if (now.difference(_lastGenerateAt).inMilliseconds >= 900) {
        _lastGenerateAt = now;
        _btnKey.currentState?.simulatePress();
      }
      return;
    }

    if (!_captureActive) return;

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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Neura',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 32),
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
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        decoration: const InputDecoration(
                          hintText:
                          'Di “oye neura…”, luego tu prompt, “terminar”, “limpiar” o “generar”.',
                          hintStyle: TextStyle(color: Color(0xFF8E8E93)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _captureActive ? Icons.mic : Icons.mic_none,
                        color: _captureActive ? Colors.redAccent : Colors.white70,
                      ),
                      onPressed: _toggleManualMic,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GenerateButton(
                key: _btnKey,
                textController: _ctrl,
                onNavigate: _stopListening,
              ),
              const SizedBox(height: 24),
              Text(
                _captureActive
                    ? 'Dictando… di “terminar” para cerrar, o “generar” para crear el holograma.'
                    : 'Modo hotword activo. Di “oye neura” para empezar.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GenerateButton extends StatefulWidget {
  final TextEditingController textController;
  final Future<void> Function() onNavigate;

  const GenerateButton({
    super.key,
    required this.textController,
    required this.onNavigate,
  });

  @override
  State<GenerateButton> createState() => _GenerateButtonState();
}

class _GenerateButtonState extends State<GenerateButton> {
  bool _loading = false;

  void simulatePress() {
    if (!_loading) _handlePress();
  }

  Future<void> _handlePress() async {
    final baseText = widget.textController.text.trim();

    if (baseText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Di o escribe un prompt primero.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final String promptToSend =
          '$baseText, fondo totalmente negro, sin ningun marco, alto nivel de detalle';

      final Uint8List bytes = await ImageAIService.generateSquareImage(
        promptToSend,
        size: 1024,
      );

      final img = MemoryImage(bytes);

      if (!mounted) return;

      await widget.onNavigate();
      await Future.delayed(const Duration(milliseconds: 120));
      await stt.SpeechToText().stop();
      await Future.delayed(const Duration(milliseconds: 150));

      await Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (_, animation, __) => PreviewPage(image: img),
          transitionsBuilder: (_, animation, __, child) {
            final tween = Tween(begin: const Offset(1, 0), end: Offset.zero)
                .chain(CurveTween(curve: Curves.easeInOut));
            return SlideTransition(position: animation.drive(tween), child: child);
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error generando imagen: $e")),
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
          backgroundColor: _loading ? accentBlue.withOpacity(0.5) : accentBlue,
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
            : const Text("Generar holograma"),
      ),
    );
  }
}*/

/*import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as sttres;

import '../services/image_ai_service.dart';
import 'preview_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final TextEditingController _ctrl = TextEditingController();
  final _speech = SpeechManager.I.speech;

  bool _engineReady = false;
  bool _isListening = false;
  bool _captureActive = false;

  String? _localeId;

  static const String _hotword = 'oye neura';
  static const String _stopWord = 'terminar';
  static const String _generateWord = 'generar';

  final StringBuffer _buffer = StringBuffer();
  Timer? _silenceTimer;

  DateTime _lastHotwordAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastGenerateAt = DateTime.fromMillisecondsSinceEpoch(0);

  final GlobalKey<_GenerateButtonState> _btnKey = GlobalKey<_GenerateButtonState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speech = stt.SpeechToText();
    _initAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _silenceTimer?.cancel();
    _ctrl.dispose();
    _shutdownMic();
    super.dispose();
  }

  Future<void> _shutdownMic() async {
    try {
      await _speech.stop();
      await Future.delayed(const Duration(milliseconds: 120));
      await _speech.cancel();
      await Future.delayed(const Duration(milliseconds: 150));
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ensureListening();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _shutdownMic();
      _isListening = false;
    }
  }

  Future<void> _stopListening() async {
    await _shutdownMic();
  }

  Future<void> _initAll() async {
    _engineReady = await _speech.initialize(
      onStatus: _onStatus,
      onError: (e) {},
    );

    if (!_engineReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Permiso de micrófono denegado o no disponible")),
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

  void _onStatus(String status) {
    _isListening = status.contains("listening");

    if (status.contains("notListening") && _engineReady) {
      Future.delayed(const Duration(milliseconds: 80), _ensureListening);
    }

    if (mounted) setState(() {});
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
        pauseFor: const Duration(minutes: 5),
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
    final reg = RegExp(r'(?:^|\s|[^\w])' + RegExp.escape(n) + r'(?:$|\s|[^\w])');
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

    if (_containsWord(text, _generateWord) && r.finalResult) {
      if (now.difference(_lastGenerateAt).inMilliseconds >= 900) {
        _lastGenerateAt = now;
        _btnKey.currentState?.simulatePress();
      }
      return;
    }

    if (!_captureActive) return;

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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Neura',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 32),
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
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        decoration: const InputDecoration(
                          hintText: 'Di “oye neura…”, luego tu prompt, “terminar”, “limpiar” o “generar”.',
                          hintStyle: TextStyle(color: Color(0xFF8E8E93)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _captureActive ? Icons.mic : Icons.mic_none,
                        color: _captureActive ? Colors.redAccent : Colors.white70,
                      ),
                      onPressed: _toggleManualMic,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GenerateButton(
                key: _btnKey,
                textController: _ctrl,
                onNavigate: _stopListening,
              ),
              const SizedBox(height: 24),
              Text(
                _captureActive
                    ? 'Dictando… di “terminar” para cerrar, o “generar” para crear el holograma.'
                    : 'Modo hotword activo. Di “oye neura” para empezar.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GenerateButton extends StatefulWidget {
  final TextEditingController textController;
  final Future<void> Function() onNavigate;

  const GenerateButton({
    super.key,
    required this.textController,
    required this.onNavigate,
  });

  @override
  State<GenerateButton> createState() => _GenerateButtonState();
}

class _GenerateButtonState extends State<GenerateButton> {
  bool _loading = false;

  Future<void> _shutdownMicCompletely() async {
    try {
      final stt.SpeechToText sttInstance = stt.SpeechToText();
      await sttInstance.stop();
      await Future.delayed(const Duration(milliseconds: 150));
      await sttInstance.cancel();
      await Future.delayed(const Duration(milliseconds: 150));
    } catch (_) {}
  }

  void simulatePress() {
    if (!_loading) _handlePress();
  }

  Future<void> _handlePress() async {
    final baseText = widget.textController.text.trim();

    if (baseText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Di o escribe un prompt primero.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final String promptToSend =
          '$baseText, fondo totalmente negro, sin ningun marco, alto nivel de detalle';

      final Uint8List bytes = await ImageAIService.generateSquareImage(
        promptToSend,
        size: 1024,
      );

      final img = MemoryImage(bytes);
      if (!mounted) return;

      await widget.onNavigate();
      await _shutdownMicCompletely();
      await Future.delayed(const Duration(milliseconds: 250));

      await Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (_, animation, __) => PreviewPage(image: img),
          transitionsBuilder: (_, animation, __, child) {
            final tween = Tween(begin: const Offset(1, 0), end: Offset.zero)
                .chain(CurveTween(curve: Curves.easeInOut));
            return SlideTransition(position: animation.drive(tween), child: child);
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error generando imagen: $e")),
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
          backgroundColor: _loading ? accentBlue.withOpacity(0.5) : accentBlue,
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
            : const Text("Generar holograma"),
      ),
    );
  }
}*/

import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as sttres;

import '../services/image_ai_service.dart';
import '../services/speech_manager.dart';
import 'preview_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final TextEditingController _ctrl = TextEditingController();
  final stt.SpeechToText _speech = SpeechManager.I.speech;

  bool _engineReady = false;
  bool _captureActive = false;

  String? _localeId;

  static const String _hotword = 'oye neura';
  static const String _stopWord = 'terminar';
  static const String _generateWord = 'generar';

  final StringBuffer _buffer = StringBuffer();
  Timer? _silenceTimer;
  Timer? _keepAliveTimer;

  DateTime _lastHotwordAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastGenerateAt = DateTime.fromMillisecondsSinceEpoch(0);

  final GlobalKey<_GenerateButtonState> _btnKey = GlobalKey<_GenerateButtonState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initAll();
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
    _shutdownMic();
    super.dispose();
  }

  Future<void> _shutdownMic() async {
    try {
      await _speech.stop();
      await Future.delayed(const Duration(milliseconds: 120));
      await _speech.cancel();
      await Future.delayed(const Duration(milliseconds: 150));
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_engineReady && !_speech.isListening) {
        _ensureListening();
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _shutdownMic();
    }
  }

  Future<void> _stopListening() async {
    await _shutdownMic();
  }

  Future<void> _initAll() async {
    _engineReady = await _speech.initialize(
      onError: (e) {},
    );

    if (!_engineReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Permiso de micrófono denegado o no disponible")),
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
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 5),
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
    final reg = RegExp(r'(?:^|\s|[^\w])' + RegExp.escape(n) + r'(?:$|\s|[^\w])');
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

    if (_containsWord(text, _generateWord) && r.finalResult) {
      if (now.difference(_lastGenerateAt).inMilliseconds >= 900) {
        _lastGenerateAt = now;
        _btnKey.currentState?.simulatePress();
      }
      return;
    }

    if (!_captureActive) return;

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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Neura',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 32),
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
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        decoration: const InputDecoration(
                          hintText: 'Di “oye neura…”, luego tu prompt, “terminar”, “limpiar” o “generar”.',
                          hintStyle: TextStyle(color: Color(0xFF8E8E93)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _captureActive ? Icons.mic : Icons.mic_none,
                        color: _captureActive ? Colors.redAccent : Colors.white70,
                      ),
                      onPressed: _toggleManualMic,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GenerateButton(
                key: _btnKey,
                textController: _ctrl,
                onNavigate: _stopListening,
              ),
              const SizedBox(height: 24),
              Text(
                _captureActive
                    ? 'Dictando… di “terminar” para cerrar, o “generar” para crear el holograma.'
                    : 'Modo hotword activo. Di “oye neura” para empezar.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GenerateButton extends StatefulWidget {
  final TextEditingController textController;
  final Future<void> Function() onNavigate;

  const GenerateButton({
    super.key,
    required this.textController,
    required this.onNavigate,
  });

  @override
  State<GenerateButton> createState() => _GenerateButtonState();
}

class _GenerateButtonState extends State<GenerateButton> {
  bool _loading = false;

  void simulatePress() {
    if (!_loading) _handlePress();
  }

  Future<void> _handlePress() async {
    final baseText = widget.textController.text.trim();

    if (baseText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Di o escribe un prompt primero.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final String promptToSend =
          '$baseText, fondo totalmente negro, sin ningun marco, alto nivel de detalle';

      final Uint8List bytes = await ImageAIService.generateSquareImage(
        promptToSend,
        size: 1024,
      );

      final img = MemoryImage(bytes);
      if (!mounted) return;

      await widget.onNavigate();

      await Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (_, animation, __) => PreviewPage(image: img),
          transitionsBuilder: (_, animation, __, child) {
            final tween = Tween(begin: const Offset(1, 0), end: Offset.zero)
                .chain(CurveTween(curve: Curves.easeInOut));
            return SlideTransition(position: animation.drive(tween), child: child);
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error generando imagen: $e")),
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
          backgroundColor: _loading ? accentBlue.withOpacity(0.5) : accentBlue,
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
            : const Text("Generar holograma"),
      ),
    );
  }
}