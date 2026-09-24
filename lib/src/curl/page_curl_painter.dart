import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Defines the corner or edge being dragged for page curl.
enum CurlCorner {
  bottomRight,
  topRight,
  bottomLeft,
  topLeft,
  rightEdge,
  leftEdge,
}

/// Computes the geometric fold line and clipping paths for a realistic page curl.
class PageCurlGeometry {
  PageCurlGeometry({
    required this.pageSize,
    required this.dragPos,
    required this.originCorner,
    this.curlRadius = 32.0,
  }) {
    _calculate();
  }

  final Size pageSize;
  final Offset dragPos;
  final CurlCorner originCorner;
  final double curlRadius;

  late Offset corner;
  late Offset midpoint;
  late double foldAngle; // angle of fold line
  late Path frontClipPath;
  late Path backClipPath;
  late Path shadowPath;
  late Matrix4 backTransform;
  late Offset foldP1;
  late Offset foldP2;
  bool isValid = false;

  void _calculate() {
    final w = pageSize.width;
    final h = pageSize.height;

    // Determine the origin corner point being curled
    switch (originCorner) {
      case CurlCorner.bottomRight:
        corner = Offset(w, h);
        break;
      case CurlCorner.topRight:
        corner = Offset(w, 0);
        break;
      case CurlCorner.bottomLeft:
        corner = Offset(0, h);
        break;
      case CurlCorner.topLeft:
        corner = Offset.zero;
        break;
      case CurlCorner.rightEdge:
        corner = Offset(w, dragPos.dy.clamp(0.0, h));
        break;
      case CurlCorner.leftEdge:
        corner = Offset(0, dragPos.dy.clamp(0.0, h));
        break;
    }

    // Distance vector from corner to touch point
    final dx = dragPos.dx - corner.dx;
    final dy = dragPos.dy - corner.dy;
    final dist = math.sqrt(dx * dx + dy * dy);

    if (dist < 1.0) {
      isValid = false;
      return;
    }

    // Midpoint between corner and drag position
    midpoint = Offset(corner.dx + dx / 2, corner.dy + dy / 2);

    // Vector angle from corner to drag position
    final dragAngle = math.atan2(dy, dx);
    // Fold line is perpendicular to drag vector
    foldAngle = dragAngle + math.pi / 2;

    // Normal unit vector pointing from midpoint towards drag position
    final nx = math.cos(dragAngle);
    final ny = math.sin(dragAngle);

    // Find intersections of fold line with page boundaries
    // Line: (x - midpoint.dx) * nx + (y - midpoint.dy) * ny = 0
    final intersections = <Offset>[];

    // Left edge (x = 0)
    if (nx.abs() > 1e-6) {
      final y = midpoint.dy - (0 - midpoint.dx) * (nx / ny);
      if (y >= -1 && y <= h + 1) intersections.add(Offset(0, y.clamp(0.0, h)));
    }
    // Right edge (x = w)
    if (nx.abs() > 1e-6) {
      final y = midpoint.dy - (w - midpoint.dx) * (nx / ny);
      if (y >= -1 && y <= h + 1) intersections.add(Offset(w, y.clamp(0.0, h)));
    }
    // Top edge (y = 0)
    if (ny.abs() > 1e-6) {
      final x = midpoint.dx - (0 - midpoint.dy) * (ny / nx);
      if (x >= -1 && x <= w + 1) intersections.add(Offset(x.clamp(0.0, w), 0));
    }
    // Bottom edge (y = h)
    if (ny.abs() > 1e-6) {
      final x = midpoint.dx - (h - midpoint.dy) * (ny / nx);
      if (x >= -1 && x <= w + 1) intersections.add(Offset(x.clamp(0.0, w), h));
    }

    // Clean duplicate intersection points
    final unique = <Offset>[];
    for (final p in intersections) {
      if (!unique.any((u) => (u.dx - p.dx).abs() < 1.0 && (u.dy - p.dy).abs() < 1.0)) {
        unique.add(p);
      }
    }

    if (unique.length < 2) {
      isValid = false;
      return;
    }

    foldP1 = unique[0];
    foldP2 = unique[1];

    // Build the front clipping path (the part of page still flat)
    frontClipPath = Path();
    final isCurlingFromRight = corner.dx > w / 2;

    if (isCurlingFromRight) {
      // Keep left spine side
      frontClipPath.moveTo(0, 0);
      frontClipPath.lineTo(0, h);
      if (foldP1.dy > foldP2.dy) {
        frontClipPath.lineTo(foldP1.dx, foldP1.dy);
        frontClipPath.lineTo(foldP2.dx, foldP2.dy);
      } else {
        frontClipPath.lineTo(foldP2.dx, foldP2.dy);
        frontClipPath.lineTo(foldP1.dx, foldP1.dy);
      }
      if (frontClipPath.getBounds().top > 0) {
        frontClipPath.lineTo(w, 0);
      }
      frontClipPath.close();
    } else {
      // Keep right spine side
      frontClipPath.moveTo(w, 0);
      frontClipPath.lineTo(w, h);
      frontClipPath.lineTo(foldP2.dx, foldP2.dy);
      frontClipPath.lineTo(foldP1.dx, foldP1.dy);
      frontClipPath.close();
    }

    // Build reflection transform across the fold line
    // 1. Translate fold line to origin
    // 2. Rotate to align with Y-axis
    // 3. Scale X by -1 (mirror)
    // 4. Invert rotations and translations
    final rad = dragAngle;
    backTransform = Matrix4.identity()
      ..translate(midpoint.dx, midpoint.dy)
      ..rotateZ(rad)
      ..scale(-1.0, 1.0, 1.0)
      ..rotateZ(-rad)
      ..translate(-midpoint.dx, -midpoint.dy);

    isValid = true;
  }
}

/// Custom painter that renders the realistic page curl cylinder, specular shine,
/// crease ambient shadow, and soft drop shadow.
class PageCurlLightingPainter extends CustomPainter {
  PageCurlLightingPainter({
    required this.pageSize,
    required this.progress, // 0.0 to 1.0
    required this.isForward,
    required this.dragYRatio,
  });

  final Size pageSize;
  final double progress;
  final bool isForward;
  final double dragYRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001 || progress >= 0.999) return;

    final w = pageSize.width;
    final h = pageSize.height;

    // Dynamic fold line position
    final curlX = isForward ? w * (1.0 - progress) : w * progress;
    final liftFactor = math.sin(progress * math.pi);
    final curlWidth = (liftFactor * 48.0 + 16.0).clamp(16.0, 80.0);

    // 1. Soft Drop Shadow cast onto underneath page
    final shadowAlpha = (liftFactor * 0.40).clamp(0.0, 0.40);
    final dropShadowWidth = (liftFactor * 60.0 + 12.0).clamp(12.0, 90.0);

    final dropShadowRect = Rect.fromLTWH(
      isForward ? curlX - dropShadowWidth : curlX,
      0,
      dropShadowWidth,
      h,
    );

    final dropShadowPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(isForward ? curlX : curlX + dropShadowWidth, 0),
        Offset(isForward ? curlX - dropShadowWidth : curlX, 0),
        [
          Colors.black.withValues(alpha: shadowAlpha),
          Colors.transparent,
        ],
      );

    canvas.drawRect(dropShadowRect, dropShadowPaint);

    // 2. Curled Cylinder Specular Lighting (Highlight Crest) & Crease Shadow
    final highlightAlpha = (liftFactor * 0.35).clamp(0.0, 0.35);
    final creaseAlpha = (liftFactor * 0.45).clamp(0.0, 0.45);

    final cylinderRect = Rect.fromLTWH(curlX - curlWidth / 2, 0, curlWidth, h);

    final cylinderPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(curlX - curlWidth / 2, 0),
        Offset(curlX + curlWidth / 2, 0),
        [
          Colors.black.withValues(alpha: creaseAlpha * 0.6),
          Colors.transparent,
          Colors.white.withValues(alpha: highlightAlpha),
          Colors.black.withValues(alpha: creaseAlpha),
        ],
        [0.0, 0.35, 0.65, 1.0],
      );

    canvas.drawRect(cylinderRect, cylinderPaint);
  }

  @override
  bool shouldRepaint(covariant PageCurlLightingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isForward != isForward ||
        oldDelegate.dragYRatio != dragYRatio;
  }
}
