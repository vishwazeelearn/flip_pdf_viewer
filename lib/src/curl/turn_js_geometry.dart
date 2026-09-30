import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Geometric calculation engine for Turn.js-style realistic page folding.
class TurnJsGeometry {

  TurnJsGeometry({
    required this.pageSize,
    required this.progress, // 0.0 to 1.0
    required this.isForward,
    this.isDual = false,
    this.touchYRatio = 0.85,
  }) {
    _compute();
  }

  final Size pageSize;
  final double progress;
  final bool isForward;
  final bool isDual;
  final double touchYRatio;

  late final Offset corner;
  late final Offset dragTarget;
  late final Offset midpoint;
  late final double foldAngle;
  late final double normalAngle;
  late final Matrix4 reflectionMatrix;
  late final List<Offset> frontPolygon;
  late final List<Offset> peeledPolygon;
  late final Path frontClipPath;
  late final Path backClipPath;
  late final Offset foldP1;
  late final Offset foldP2;
  bool isValid = false;

  void _compute() {
    final w = pageSize.width;
    final h = pageSize.height;
    final t = progress.clamp(0.0, 1.0);

    if (t <= 0.0001 || t >= 0.9999 || w <= 0 || h <= 0) {
      isValid = false;
      return;
    }

    final isBottom = touchYRatio >= 0.5;
    final startY = isBottom ? h : 0.0;

    // 1. Origin corner
    if (isForward) {
      corner = Offset(w, startY);
    } else {
      corner = Offset(0.0, startY);
    }

    // 2. Dynamic target position during flip
    // Lift factor creates natural upward/downward curl arc during the turn
    final liftFactor = math.sin(t * math.pi);
    final maxLiftY = h * 0.22;
    final targetY = isBottom ? (h - liftFactor * maxLiftY) : (liftFactor * maxLiftY);

    double targetX;
    final double sweepDist = isDual ? w : (2.0 * w);
    if (isForward) {
      // Moves from w towards (w - sweepDist)
      // For dual spread: moves from w to 0 (midpoint moves from w to w/2 = spine)
      // For single page: moves from w to -w (midpoint moves from w to 0 = spine)
      targetX = w - sweepDist * t;
    } else {
      // Moves from 0 towards sweepDist
      // For dual spread: moves from 0 to w (midpoint moves from 0 to w/2 = spine)
      // For single page: moves from 0 to 2*w (midpoint moves from 0 to w = spine)
      targetX = sweepDist * t;
    }

    dragTarget = Offset(targetX, targetY);

    // 3. Vector from corner to drag target
    final dx = dragTarget.dx - corner.dx;
    final dy = dragTarget.dy - corner.dy;
    final dist = math.sqrt(dx * dx + dy * dy);

    if (dist < 1.0) {
      isValid = false;
      return;
    }

    // Midpoint on fold line
    midpoint = Offset(corner.dx + dx / 2.0, corner.dy + dy / 2.0);

    // Normal vector direction (from corner towards drag target)
    normalAngle = math.atan2(dy, dx);
    foldAngle = normalAngle + math.pi / 2.0;

    final nx = math.cos(normalAngle);
    final ny = math.sin(normalAngle);

    // Signed distance function: s(x, y) = (x - mx)*nx + (y - my)*ny
    double signedDist(Offset p) => (p.dx - midpoint.dx) * nx + (p.dy - midpoint.dy) * ny;

    final sCorner = signedDist(corner);

    // 4. Polygon clipping using Sutherland-Hodgman against the fold half-plane
    final pageRect = [
      const Offset(0, 0),
      Offset(w, 0),
      Offset(w, h),
      Offset(0, h),
    ];

    frontPolygon = _clipPolygon(
      pageRect,
      signedDist,
      keepCondition: (s) => (sCorner < 0) ? (s >= 0) : (s <= 0),
    );

    peeledPolygon = _clipPolygon(
      pageRect,
      signedDist,
      keepCondition: (s) => (sCorner < 0) ? (s <= 0) : (s >= 0),
    );

    if (frontPolygon.length < 3 || peeledPolygon.length < 3) {
      isValid = false;
      return;
    }

    // 5. Find fold line intersection points on boundary
    final intersections = <Offset>[];
    for (int i = 0; i < pageRect.length; i++) {
      final p1 = pageRect[i];
      final p2 = pageRect[(i + 1) % pageRect.length];
      final s1 = signedDist(p1);
      final s2 = signedDist(p2);
      if ((s1 < 0 && s2 > 0) || (s1 > 0 && s2 < 0)) {
        final ratio = s1 / (s1 - s2);
        final inter = Offset(p1.dx + ratio * (p2.dx - p1.dx), p1.dy + ratio * (p2.dy - p1.dy));
        intersections.add(inter);
      }
    }

    if (intersections.length >= 2) {
      foldP1 = intersections[0];
      foldP2 = intersections[1];
    } else {
      foldP1 = frontPolygon.first;
      foldP2 = frontPolygon.last;
    }

    // 6. Build front clip path with organic bezier curvature along the fold
    final foldMid = Offset((foldP1.dx + foldP2.dx) / 2.0, (foldP1.dy + foldP2.dy) / 2.0);
    final foldBulge = liftFactor * 8.0;
    final foldControl = Offset(foldMid.dx + nx * foldBulge, foldMid.dy + ny * foldBulge);

    frontClipPath = Path();
    if (frontPolygon.isNotEmpty) {
      frontClipPath.moveTo(frontPolygon[0].dx, frontPolygon[0].dy);
      for (int i = 1; i < frontPolygon.length; i++) {
        final p = frontPolygon[i];
        final prev = frontPolygon[i - 1];
        // If this segment is the fold line between foldP1 and foldP2, draw an organic bezier arc
        if (((prev - foldP1).distance < 2.0 && (p - foldP2).distance < 2.0) ||
            ((prev - foldP2).distance < 2.0 && (p - foldP1).distance < 2.0)) {
          frontClipPath.quadraticBezierTo(foldControl.dx, foldControl.dy, p.dx, p.dy);
        } else {
          frontClipPath.lineTo(p.dx, p.dy);
        }
      }
      frontClipPath.close();
    }

    // 7. Build back clip path (peeled flap)
    backClipPath = Path();
    if (peeledPolygon.isNotEmpty) {
      backClipPath.moveTo(peeledPolygon[0].dx, peeledPolygon[0].dy);
      for (int i = 1; i < peeledPolygon.length; i++) {
        final p = peeledPolygon[i];
        final prev = peeledPolygon[i - 1];
        if (((prev - foldP1).distance < 2.0 && (p - foldP2).distance < 2.0) ||
            ((prev - foldP2).distance < 2.0 && (p - foldP1).distance < 2.0)) {
          backClipPath.quadraticBezierTo(foldControl.dx, foldControl.dy, p.dx, p.dy);
        } else {
          backClipPath.lineTo(p.dx, p.dy);
        }
      }
      backClipPath.close();
    }

    // 8. 2D Reflection Matrix across the fold line
    // Translates to midpoint, rotates to align fold line with Y axis, scales X by -1, and inverts.
    reflectionMatrix = Matrix4.identity()
      ..translate(midpoint.dx, midpoint.dy)
      ..rotateZ(normalAngle)
      ..scale(-1.0, 1.0, 1.0)
      ..rotateZ(-normalAngle)
      ..translate(-midpoint.dx, -midpoint.dy);

    isValid = true;
  }

  List<Offset> _clipPolygon(
    List<Offset> poly,
    double Function(Offset) distFn, {
    required bool Function(double) keepCondition,
  }) {
    final output = <Offset>[];
    if (poly.isEmpty) return output;

    for (int i = 0; i < poly.length; i++) {
      final cur = poly[i];
      final next = poly[(i + 1) % poly.length];
      final dCur = distFn(cur);
      final dNext = distFn(next);
      final curIn = keepCondition(dCur);
      final nextIn = keepCondition(dNext);

      if (curIn && nextIn) {
        output.add(next);
      } else if (curIn && !nextIn) {
        final ratio = dCur / (dCur - dNext);
        output.add(Offset(
          cur.dx + ratio * (next.dx - cur.dx),
          cur.dy + ratio * (next.dy - cur.dy),
        ));
      } else if (!curIn && nextIn) {
        final ratio = dCur / (dCur - dNext);
        output.add(Offset(
          cur.dx + ratio * (next.dx - cur.dx),
          cur.dy + ratio * (next.dy - cur.dy),
        ));
        output.add(next);
      }
    }
    return output;
  }
}
