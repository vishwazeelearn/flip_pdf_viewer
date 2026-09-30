import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'turn_js_geometry.dart';
import 'turn_js_curl_painter.dart';

/// Reusable polygon clipper for page clipping.
class PolygonClipper extends CustomClipper<Path> {
  const PolygonClipper(this.clipPath);

  final Path clipPath;

  @override
  Path getClip(Size size) => clipPath;

  @override
  bool shouldReclip(covariant PolygonClipper oldClipper) => oldClipper.clipPath != clipPath;
}

/// Widget that renders Turn.js-style realistic page curling with corner peeling,
/// 3-layer depth, dynamic lighting, and paper drop shadows.
class TurnJsPageCurlWidget extends StatelessWidget {
  const TurnJsPageCurlWidget({
    super.key,
    required this.pageSize,
    required this.progress,
    required this.isForward,
    this.isDual = false,
    required this.touchYRatio,
    required this.frontPage,
    required this.backPage,
    required this.underneathPage,
    this.destinationPage,
    this.showShadow = true,
  });

  final Size pageSize;
  final double progress;
  final bool isForward;
  final bool isDual;
  final double touchYRatio;
  final Widget frontPage;
  final Widget backPage;
  final Widget underneathPage;
  final Widget? destinationPage;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0.001) {
      return SizedBox(
        width: pageSize.width,
        height: pageSize.height,
        child: frontPage,
      );
    }

    if (progress >= 0.999) {
      return SizedBox(
        width: pageSize.width,
        height: pageSize.height,
        child: destinationPage ?? underneathPage,
      );
    }

    final geometry = TurnJsGeometry(
      pageSize: pageSize,
      progress: progress,
      isForward: isForward,
      isDual: isDual,
      touchYRatio: touchYRatio,
    );

    if (!geometry.isValid) {
      return SizedBox(
        width: pageSize.width,
        height: pageSize.height,
        child: frontPage,
      );
    }

    return ClipRect(
      child: SizedBox(
        width: pageSize.width,
        height: pageSize.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
          // 1. Underneath destination page revealed by the peel
          underneathPage,

          // 2. Drop shadow cast onto underneath page along the fold
          if (showShadow)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: TurnJsDropShadowPainter(
                    geometry: geometry,
                    progress: progress,
                  ),
                ),
              ),
            ),

          // 3. Flat remaining portion of the front page
          ClipPath(
            clipper: PolygonClipper(geometry.frontClipPath),
            child: frontPage,
          ),

          // 4. Folded flap (Backside of the turning page reflected across the fold line)
          Transform(
            transform: geometry.reflectionMatrix,
            child: ClipPath(
              clipper: PolygonClipper(geometry.backClipPath),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()..rotateY(math.pi), // Mirror horizontally for reverse reading
                child: backPage,
              ),
            ),
          ),

          // 5. Specular highlight ridge & crease shadow along the fold of the flap
          if (showShadow)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: TurnJsFlapLightingPainter(
                    geometry: geometry,
                    progress: progress,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }
}
