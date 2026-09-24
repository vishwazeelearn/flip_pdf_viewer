import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'turn_js_geometry.dart';

/// Drop shadow cast by the turning page onto the base page underneath.
class TurnJsDropShadowPainter extends CustomPainter {
  TurnJsDropShadowPainter({
    required this.geometry,
    required this.progress,
  });

  final TurnJsGeometry geometry;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (!geometry.isValid) return;

    final liftFactor = math.sin(progress * math.pi);
    if (liftFactor < 0.01) return;

    final p1 = geometry.foldP1;
    final p2 = geometry.foldP2;
    final nx = math.cos(geometry.normalAngle);
    final ny = math.sin(geometry.normalAngle);

    // Direction away from peeled corner (into underneath area)
    final shadowDist = (liftFactor * 65.0 + 12.0).clamp(12.0, 95.0);
    final shadowAlpha = (liftFactor * 0.42).clamp(0.0, 0.42);

    final dirX = -nx * shadowDist;
    final dirY = -ny * shadowDist;

    final shadowPath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p2.dx + dirX, p2.dy + dirY)
      ..lineTo(p1.dx + dirX, p1.dy + dirY)
      ..close();

    final midFold = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
    final midShadow = Offset(midFold.dx + dirX, midFold.dy + dirY);

    final paint = Paint()
      ..shader = ui.Gradient.linear(
        midFold,
        midShadow,
        [
          Colors.black.withValues(alpha: shadowAlpha),
          Colors.black.withValues(alpha: shadowAlpha * 0.35),
          Colors.transparent,
        ],
        [0.0, 0.4, 1.0],
      );

    canvas.drawPath(shadowPath, paint);
  }

  @override
  bool shouldRepaint(covariant TurnJsDropShadowPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// Cylinder crease lighting and specular highlight along the fold on the turned flap.
class TurnJsFlapLightingPainter extends CustomPainter {
  TurnJsFlapLightingPainter({
    required this.geometry,
    required this.progress,
  });

  final TurnJsGeometry geometry;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (!geometry.isValid) return;

    final liftFactor = math.sin(progress * math.pi);
    if (liftFactor < 0.01) return;

    final p1 = geometry.foldP1;
    final p2 = geometry.foldP2;
    final nx = math.cos(geometry.normalAngle);
    final ny = math.sin(geometry.normalAngle);

    // Cylinder curl width extending along the normal
    final curlWidth = (liftFactor * 55.0 + 18.0).clamp(18.0, 80.0);
    final dirX = nx * curlWidth;
    final dirY = ny * curlWidth;

    final bandPath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p2.dx + dirX, p2.dy + dirY)
      ..lineTo(p1.dx + dirX, p1.dy + dirY)
      ..close();

    final midFold = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
    final midEnd = Offset(midFold.dx + dirX, midFold.dy + dirY);

    final highlightAlpha = (liftFactor * 0.45).clamp(0.0, 0.45);
    final creaseAlpha = (liftFactor * 0.50).clamp(0.0, 0.50);

    final paint = Paint()
      ..shader = ui.Gradient.linear(
        midFold,
        midEnd,
        [
          Colors.black.withValues(alpha: creaseAlpha),
          Colors.black.withValues(alpha: creaseAlpha * 0.25),
          Colors.white.withValues(alpha: highlightAlpha), // Specular ridge
          Colors.black.withValues(alpha: creaseAlpha * 0.2),
          Colors.transparent,
        ],
        [0.0, 0.15, 0.45, 0.75, 1.0],
      );

    canvas.drawPath(bandPath, paint);
  }

  @override
  bool shouldRepaint(covariant TurnJsFlapLightingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
