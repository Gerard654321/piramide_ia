/*import 'package:flutter/material.dart';
import 'dart:math' as math;

class HologramView extends StatefulWidget {
  final ImageProvider image;
  final double marginPercent;
  final bool invertLayout;

  const HologramView({
    super.key,
    required this.image,
    this.marginPercent = 0.04,
    this.invertLayout = false,
  });

  @override
  State<HologramView> createState() => _HologramViewState();
}

class _HologramViewState extends State<HologramView> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 5))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return LayoutBuilder(builder: (_, c) {
          final w = c.maxWidth;
          final h = c.maxHeight;
          final size = w < h ? w : h;
          final imgSize = size * (0.5 - widget.marginPercent);
          final topFlipY = widget.invertLayout ? false : true;
          final bottomFlipY = widget.invertLayout ? true : false;

          final tilt = math.sin(_controller.value * 2 * math.pi) * 0.05;
          final floatY = math.sin(_controller.value * 2 * math.pi) * 20;
          final pulse = 1 + math.sin(_controller.value * 2 * math.pi) * 0.03;

          Widget quad({required Alignment align, bool flipX = false, bool flipY = false, required double offsetY}) {
            return Align(
              alignment: align,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..scale(flipX ? -pulse : pulse, flipY ? -pulse : pulse)
                  ..rotateZ(tilt)
                  ..translate(0.0, offsetY + floatY),
                child: Image(
                  image: widget.image,
                  width: imgSize,
                  height: imgSize,
                  fit: BoxFit.cover,
                ),
              ),
            );
          }

          return Stack(children: [
            Positioned.fill(child: Container(color: Colors.black)),
            quad(align: const Alignment(0, -1), flipY: topFlipY, offsetY: -10),
            quad(align: const Alignment(0, 1), flipY: bottomFlipY, offsetY: 10),
            quad(align: const Alignment(-1, 0), flipX: true, offsetY: 0),
            quad(align: const Alignment(1, 0), flipX: false, offsetY: 0),
          ]);
        });
      },
    );
  }
}*/

import 'package:flutter/material.dart';
import 'dart:math' as math;

class HologramView extends StatefulWidget {
  final ImageProvider image;
  final double marginPercent;
  final bool invertLayout;

  const HologramView({
    super.key,
    required this.image,
    this.marginPercent = 0.08,
    this.invertLayout = false,
  });

  @override
  State<HologramView> createState() => _HologramViewState();
}

class _HologramViewState extends State<HologramView>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
    AnimationController(vsync: this, duration: const Duration(seconds: 5))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return LayoutBuilder(builder: (_, c) {
          final w = c.maxWidth;
          final h = c.maxHeight;
          final size = w < h ? w : h;

          final imgSize = size * (0.65 - widget.marginPercent);

          final tilt = math.sin(_controller.value * 2 * math.pi) * 0.05;
          final floatY = math.sin(_controller.value * 2 * math.pi) * 20;
          final pulse = 1 + math.sin(_controller.value * 2 * math.pi) * 0.03;

          Widget quad({
            required Alignment align,
            required double rotateZ,
            required double offsetY,
            double scaleFactor = 1.0,
          }) {
            return Align(
              alignment: align,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..scale(scaleFactor * pulse, scaleFactor * pulse)
                  ..rotateZ(rotateZ + tilt)
                  ..translate(0.0, offsetY + floatY),
                child: Image(
                  image: widget.image,
                  width: imgSize,
                  height: imgSize,
                  fit: BoxFit.cover,
                ),
              ),
            );
          }

          return Stack(
            children: [
              Positioned.fill(child: Container(color: Colors.black)),

              quad(
                align: const Alignment(0, -1),
                rotateZ: math.pi,
                offsetY: -200,
                scaleFactor: 0.70,
              ),

              quad(
                align: const Alignment(0, 1),
                rotateZ: 0,
                offsetY: -200,
                scaleFactor: 0.70,
              ),

              quad(
                align: const Alignment(-1, 0),
                rotateZ: math.pi / 2,
                offsetY: 40,
                scaleFactor: 0.70,
              ),

              quad(
                align: const Alignment(1, 0),
                rotateZ: -math.pi / 2,
                offsetY: 40,
                scaleFactor: 0.70,
              ),
            ],
          );
        });
      },
    );
  }
}