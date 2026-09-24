import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Clips a page with a dynamic physical bezier curve along its top, bottom, and free edges
/// to simulate flexible paper bending and outward billowing during a page turn.
class CurvedPageClipper extends CustomClipper<Path> {
  const CurvedPageClipper({
    required this.progress,
    required this.isForward,
    required this.alignment,
  });

  final double progress;
  final bool isForward;
  final Alignment alignment;

  @override
  Path getClip(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;

    final normalizedProgress = progress.clamp(0.0, 1.0);
    final liftFactor = math.sin(normalizedProgress * math.pi);

    if (liftFactor < 0.001) {
      path.addRect(Rect.fromLTWH(0, 0, w, h));
      return path;
    }

    // Dynamic outward horizontal and vertical curvature
    final double hArc = liftFactor * 40.0;
    final double vArc = liftFactor * 32.0;

    final bool isPinnedAtLeft = alignment == Alignment.centerLeft;

    if (isPinnedAtLeft) {
      // Pinned at left spine (x = 0) - Forward turn: curls outward to the right
      path.moveTo(0, 0);
      // Top edge outward arc
      path.quadraticBezierTo(w * 0.5, -vArc * 0.6, w + hArc * 0.3, -vArc * 0.2);
      // Free right edge outward billowing curve
      path.cubicTo(
        w + hArc * 1.4,
        h * 0.3,
        w + hArc * 1.6,
        h * 0.7,
        w + hArc * 0.3,
        h + vArc * 0.2,
      );
      // Bottom edge outward arc returning to spine
      path.quadraticBezierTo(w * 0.5, h + vArc * 0.6, 0, h);
      path.close();
    } else {
      // Pinned at right spine (x = w) - Backward turn: curls outward to the left
      path.moveTo(w, 0);
      // Top edge outward arc
      path.quadraticBezierTo(w * 0.5, -vArc * 0.6, -hArc * 0.3, -vArc * 0.2);
      // Free left edge outward billowing curve
      path.cubicTo(
        -hArc * 1.4,
        h * 0.3,
        -hArc * 1.6,
        h * 0.7,
        -hArc * 0.3,
        h + vArc * 0.2,
      );
      // Bottom edge outward arc returning to spine
      path.quadraticBezierTo(w * 0.5, h + vArc * 0.6, w, h);
      path.close();
    }

    return path;
  }

  @override
  bool shouldReclip(covariant CurvedPageClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.isForward != isForward ||
        oldClipper.alignment != alignment;
  }
}
