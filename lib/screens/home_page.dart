import 'package:flutter/material.dart';
import '../services/image_ai_service.dart';
import 'preview_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _ctrl = TextEditingController(
      text: 'A futuristic neon hummingbird, black background, high detail');
  bool _loading = false;
  ImageProvider? _img;

  Future<void> _generate() async {
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final bytes =
      await ImageAIService.generateSquareImage(_ctrl.text, size: 1024);
      setState(() => _img = MemoryImage(bytes));
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PreviewPage(image: _img!)));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generando imagen: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold( // 🔑 Ahora sí tienes un Material ancestor
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pirámide Holográfica 3D con IA',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Escribe tu prompt...',
                  border: OutlineInputBorder(),
                  filled: true,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loading ? null : _generate,
                child: _loading
                    ? const CircularProgressIndicator()
                    : const Text('Generar holograma'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tip: Usa fondo negro en el prompt para mejor contraste.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}