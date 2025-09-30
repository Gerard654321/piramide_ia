import 'package:flutter/material.dart';

class HologramView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final size = w < h ? w : h;
      final center = Offset(w/2, h/2);
      final imgSize = size * (0.5 - marginPercent);

      Widget quad({required Alignment align, bool flipX=false, bool flipY=false}) {
        return Align(
          alignment: align,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..scale(flipX ? -1.0 : 1.0, flipY ? -1.0 : 1.0),
            child: Image(
              image: image,
              width: imgSize,
              height: imgSize,
              fit: BoxFit.cover,
            ),
          ),
        );
      }

      final topFlipY = invertLayout ? false : true;
      final bottomFlipY = invertLayout ? true : false;

      return Stack(children: [
        Positioned.fill(child: Container(color: Colors.black)),
        quad(align: const Alignment(0, -1), flipY: topFlipY),
        quad(align: const Alignment(0, 1),  flipY: bottomFlipY),
        quad(align: const Alignment(-1, 0), flipX: true),
        quad(align: const Alignment(1, 0),  flipX: false),
      ]);
    });
  }
}