import 'package:flutter/material.dart';
import '../widgets/hologram_view.dart';

class PreviewPage extends StatefulWidget {
  final ImageProvider image;
  const PreviewPage({super.key, required this.image});

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  double marginPct = 0.08;
  bool invertLayout = false;
  bool showGuides = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: HologramView(
              image: widget.image,
              marginPercent: marginPct,
              invertLayout: invertLayout
          ),
        ),
        if (showGuides)
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GuidesPainter()))),
        Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _btn('- Margen', () => setState(() => marginPct = (marginPct - 0.01).clamp(0.02, 0.2))),
                  _btn('Guias', () => setState(() => showGuides = !showGuides)),
                  _btn('Flip', () => setState(() => invertLayout = !invertLayout)),
                  _btn('+ Margen', () => setState(() => marginPct = (marginPct + 0.01).clamp(0.02, 0.2))),
                ]
            )
        )
      ]),
    );
  }
  Widget _btn(String txt, VoidCallback onTap) => ElevatedButton(onPressed: onTap, child: Text(txt));
}

class _GuidesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withOpacity(0.15)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(size.width/2, 0), Offset(size.width/2, size.height), p);
    canvas.drawLine(Offset(0, size.height/2), Offset(size.width, size.height/2), p);
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(r, p..style = PaintingStyle.stroke);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}