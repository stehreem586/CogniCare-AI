import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/relationship_node_model.dart';

class RelationshipGraphPainter extends CustomPainter {
  final List<RelationshipNode> nodes;
  final List<RelationshipEdge> edges;
  final RelationshipNode? selectedNode;
  final String patientName;
  final double animationProgress;

  RelationshipGraphPainter({
    required this.nodes,
    required this.edges,
    this.selectedNode,
    this.patientName = 'Patient',
    this.animationProgress = 1.0,
  });

  Set<String> _highlightedNodeIds() {
    final selected = selectedNode;
    if (selected == null) {
      return nodes.map((n) => n.id).toSet();
    }
    final ids = <String>{selected.id};
    for (final edge in edges) {
      if (edge.sourceNodeId == selected.id && edge.targetNodeId != 'center') {
        ids.add(edge.targetNodeId);
      } else if (edge.targetNodeId == selected.id &&
          edge.sourceNodeId != 'center') {
        ids.add(edge.sourceNodeId);
      }
    }
    return ids;
  }

  bool _isEdgeHighlighted(
    RelationshipEdge edge,
    Set<String> highlightedIds,
  ) {
    final selected = selectedNode;
    if (selected == null) return true;
    if (edge.sourceNodeId == selected.id || edge.targetNodeId == selected.id) {
      return true;
    }
    if (edge.sourceNodeId == 'center' &&
        highlightedIds.contains(edge.targetNodeId)) {
      return true;
    }
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.48);
    final graphRadius = min(size.width * 0.40, size.height * 0.39);
    final highlightedIds = _highlightedNodeIds();

    // 1. Central Patient Halo
    _paintCenterGlow(canvas, center);

    // 2. Entity-to-Event / Entity-to-Entity Links
    _paintEntityEdges(canvas, center, graphRadius, highlightedIds);

    // 3. Radial Links from Patient Center
    _paintRadialEdges(canvas, center, graphRadius, highlightedIds);

    // 4. Center Patient Node with Name Label
    _paintCenterNode(canvas, center);

    // 5. Outer Person / Place / Event Nodes with Readable Labels
    _paintNodes(canvas, center, graphRadius, highlightedIds);
  }

  void _paintCenterGlow(Canvas canvas, Offset center) {
    final outerHalo = Paint()
      ..color = AppColors.success.withValues(alpha: 0.12 * animationProgress)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 66, outerHalo);

    final middleHalo = Paint()
      ..color = AppColors.success.withValues(alpha: 0.22 * animationProgress)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 46, middleHalo);
  }

  void _paintCenterNode(Canvas canvas, Offset center) {
    const centerRadius = 25.0;
    canvas.drawCircle(
      center,
      centerRadius,
      Paint()..color = AppColors.navyDeep,
    );
    canvas.drawCircle(
      center,
      centerRadius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    // Friendly patient avatar inside center circle
    canvas.drawCircle(
      Offset(center.dx, center.dy - 5),
      7,
      Paint()..color = const Color(0xFF86EFAC),
    );
    final body = Path()
      ..moveTo(center.dx - 13, center.dy + 14)
      ..quadraticBezierTo(center.dx, center.dy + 3, center.dx + 13, center.dy + 14)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF4ADE80));

    final shortName = patientName.trim().isEmpty
        ? 'Patient'
        : patientName.trim().split(RegExp(r'\s+')).first;
    _paintLabelPill(
      canvas,
      center: Offset(center.dx, center.dy + centerRadius + 12),
      text: shortName,
      bgColor: AppColors.navyDeep,
      borderColor: const Color(0xFF4ADE80),
      maxWidth: 96,
    );
  }

  void _paintRadialEdges(
    Canvas canvas,
    Offset center,
    double graphRadius,
    Set<String> highlightedIds,
  ) {
    for (final edge in edges) {
      if (edge.isDashed) continue;

      final targetNode = nodes.cast<RelationshipNode?>().firstWhere(
        (n) => n?.id == edge.targetNodeId,
        orElse: () => null,
      );
      if (targetNode == null) continue;

      final nodePos = _getNodePosition(center, targetNode, graphRadius);
      final highlighted = _isEdgeHighlighted(edge, highlightedIds);

      final linePaint = Paint()
        ..color = highlighted
            ? const Color(0xFF4ADE80).withValues(alpha: 0.9)
            : AppColors.success.withValues(alpha: 0.16)
        ..strokeWidth = highlighted && selectedNode != null ? 2.6 : 1.8
        ..style = PaintingStyle.stroke;
      canvas.drawLine(center, nodePos, linePaint);

      // Show edge label only when a node is selected so labels never collide.
      if (selectedNode != null && highlighted && edge.label.isNotEmpty) {
        _paintEdgeLabel(canvas, center, nodePos, edge.label);
      }
    }
  }

  void _paintEntityEdges(
    Canvas canvas,
    Offset center,
    double graphRadius,
    Set<String> highlightedIds,
  ) {
    for (final edge in edges) {
      if (!edge.isDashed) continue;

      final sourceNode = nodes.cast<RelationshipNode?>().firstWhere(
        (n) => n?.id == edge.sourceNodeId,
        orElse: () => null,
      );
      final targetNode = nodes.cast<RelationshipNode?>().firstWhere(
        (n) => n?.id == edge.targetNodeId,
        orElse: () => null,
      );
      if (sourceNode == null || targetNode == null) continue;

      final pos1 = _getNodePosition(center, sourceNode, graphRadius);
      final pos2 = _getNodePosition(center, targetNode, graphRadius);
      final highlighted = _isEdgeHighlighted(edge, highlightedIds);

      final mid = Offset((pos1.dx + pos2.dx) / 2, (pos1.dy + pos2.dy) / 2);
      final dir = Offset(mid.dx - center.dx, mid.dy - center.dy);
      final dist = sqrt(dir.dx * dir.dx + dir.dy * dir.dy);
      final controlPoint = dist > 0
          ? Offset(mid.dx + (dir.dx / dist) * 18, mid.dy + (dir.dy / dist) * 18)
          : mid;

      final path = Path()
        ..moveTo(pos1.dx, pos1.dy)
        ..quadraticBezierTo(controlPoint.dx, controlPoint.dy, pos2.dx, pos2.dy);

      final edgeColor = highlighted
          ? const Color(0xFF93C5FD).withValues(alpha: selectedNode != null ? 0.95 : 0.65)
          : const Color(0xFF60A5FA).withValues(alpha: 0.14);

      if (highlighted && selectedNode != null) {
        canvas.drawPath(
          path,
          Paint()
            ..color = edgeColor
            ..strokeWidth = 2.2
            ..style = PaintingStyle.stroke,
        );
        if (edge.label.isNotEmpty) {
          _paintEdgeLabel(canvas, pos1, pos2, edge.label, via: controlPoint);
        }
      } else {
        _drawDashedPath(canvas, path, edgeColor);
      }
    }
  }

  void _paintEdgeLabel(
    Canvas canvas,
    Offset p1,
    Offset p2,
    String label, {
    Offset? via,
  }) {
    final anchor = via != null
        ? Offset(
            0.25 * p1.dx + 0.5 * via.dx + 0.25 * p2.dx,
            0.25 * p1.dy + 0.5 * via.dy + 0.25 * p2.dy,
          )
        : Offset((p1.dx + p2.dx) * 0.5, (p1.dy + p2.dy) * 0.5);

    // Skip edge pill if the segment is too short or the pill would overlap
    // either endpoint circle or its bottom label pill.
    if ((p2 - p1).distance < 108) return;
    final p1Label = Offset(p1.dx, p1.dy + 34);
    final p2Label = Offset(p2.dx, p2.dy + 34);
    if ((anchor - p1).distance < 42 ||
        (anchor - p2).distance < 42 ||
        (anchor - p1Label).distance < 28 ||
        (anchor - p2Label).distance < 28) {
      return;
    }

    _paintLabelPill(
      canvas,
      center: anchor,
      text: label,
      bgColor: const Color(0xFF072344).withValues(alpha: 0.92),
      borderColor: const Color(0xFF60A5FA).withValues(alpha: 0.6),
      fontSize: 10.0,
      maxWidth: 64,
    );
  }

  void _paintNodes(
    Canvas canvas,
    Offset center,
    double graphRadius,
    Set<String> highlightedIds,
  ) {
    // Draw dimmed nodes first, then highlighted/selected nodes on top.
    final ordered = [...nodes]
      ..sort((a, b) {
        final ah = highlightedIds.contains(a.id) ? 1 : 0;
        final bh = highlightedIds.contains(b.id) ? 1 : 0;
        if (ah != bh) return ah.compareTo(bh);
        final asel = selectedNode?.id == a.id ? 1 : 0;
        final bsel = selectedNode?.id == b.id ? 1 : 0;
        return asel.compareTo(bsel);
      });

    for (final node in ordered) {
      final pos = _getNodePosition(center, node, graphRadius);
      final isSelected = selectedNode != null && selectedNode!.id == node.id;
      final highlighted = highlightedIds.contains(node.id);
      final opacity = highlighted ? 1.0 : 0.24;
      const radius = 21.0;

      if (isSelected) {
        final glowPaint = Paint()
          ..color = node.primaryColor.withValues(alpha: 0.42)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pos, radius + 9, glowPaint);
      }

      switch (node.type) {
        case RelationshipNodeType.person:
          canvas.drawCircle(
            pos,
            radius,
            Paint()..color = const Color(0xFF0A294E).withValues(alpha: 0.9 * opacity),
          );
          canvas.drawCircle(
            pos,
            radius,
            Paint()
              ..color = const Color(0xFF3B82F6).withValues(alpha: opacity)
              ..style = PaintingStyle.stroke
              ..strokeWidth = isSelected ? 3.4 : 2.6,
          );
          _paintPersonAvatar(canvas, pos, radius, opacity);
          break;

        case RelationshipNodeType.place:
          canvas.drawCircle(
            pos,
            radius,
            Paint()..color = AppColors.successDark.withValues(alpha: opacity),
          );
          canvas.drawCircle(
            pos,
            radius,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.9 * opacity)
              ..style = PaintingStyle.stroke
              ..strokeWidth = isSelected ? 2.8 : 1.8,
          );
          _paintPlacePinIcon(canvas, pos, radius, opacity);
          break;

        case RelationshipNodeType.event:
          canvas.drawCircle(
            pos,
            radius,
            Paint()..color = AppColors.success.withValues(alpha: opacity),
          );
          canvas.drawCircle(
            pos,
            radius,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.9 * opacity)
              ..style = PaintingStyle.stroke
              ..strokeWidth = isSelected ? 2.8 : 1.8,
          );
          _paintEventStarIcon(canvas, pos, radius, opacity);
          break;
      }

      _paintLabelPill(
        canvas,
        center: Offset(pos.dx, pos.dy + radius + 12),
        text: node.name,
        bgColor: const Color(0xFF072344).withValues(alpha: 0.92 * opacity),
        borderColor: node.primaryColor.withValues(alpha: 0.75 * opacity),
        textOpacity: opacity,
        fontSize: 11,
        maxWidth: 102,
      );
    }
  }

  void _paintPersonAvatar(
    Canvas canvas,
    Offset center,
    double radius,
    double opacity,
  ) {
    final headCenter = Offset(center.dx, center.dy - radius * 0.18);
    canvas.drawCircle(
      headCenter,
      radius * 0.32,
      Paint()..color = const Color(0xFFFDE68A).withValues(alpha: opacity),
    );

    final bodyPaint = Paint()
      ..color = AppColors.success.withValues(alpha: opacity);
    final bodyPath = Path()
      ..moveTo(center.dx - radius * 0.56, center.dy + radius * 0.62)
      ..quadraticBezierTo(
        center.dx,
        center.dy + radius * 0.14,
        center.dx + radius * 0.56,
        center.dy + radius * 0.62,
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius - 2),
        0.5,
        2.14,
        false,
      )
      ..close();
    canvas.drawPath(bodyPath, bodyPaint);
  }

  void _paintPlacePinIcon(
    Canvas canvas,
    Offset center,
    double radius,
    double opacity,
  ) {
    final pinPaint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;
    final pin = Path()
      ..moveTo(center.dx, center.dy + radius * 0.48)
      ..quadraticBezierTo(
        center.dx - radius * 0.48,
        center.dy + radius * 0.05,
        center.dx - radius * 0.36,
        center.dy - radius * 0.22,
      )
      ..arcToPoint(
        Offset(center.dx + radius * 0.36, center.dy - radius * 0.22),
        radius: Radius.circular(radius * 0.4),
        clockwise: true,
      )
      ..quadraticBezierTo(
        center.dx + radius * 0.48,
        center.dy + radius * 0.05,
        center.dx,
        center.dy + radius * 0.48,
      )
      ..close();
    canvas.drawPath(pin, pinPaint);
    canvas.drawCircle(
      Offset(center.dx, center.dy - radius * 0.16),
      radius * 0.16,
      Paint()..color = AppColors.successDark.withValues(alpha: opacity),
    );
  }

  void _paintEventStarIcon(
    Canvas canvas,
    Offset center,
    double radius,
    double opacity,
  ) {
    final star = Path();
    const points = 5;
    final outerR = radius * 0.48;
    final innerR = radius * 0.22;
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = -pi / 2 + (pi * i / points);
      final pt = Offset(center.dx + r * cos(angle), center.dy + r * sin(angle));
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();
    canvas.drawPath(
      star,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
  }

  void _paintLabelPill(
    Canvas canvas, {
    required Offset center,
    required String text,
    required Color bgColor,
    required Color borderColor,
    double textOpacity = 1.0,
    double fontSize = 11.5,
    double maxWidth = 96,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white.withValues(alpha: textOpacity),
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);

    final pillW = textPainter.width + 12;
    final pillH = textPainter.height + 5;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: pillW, height: pillH),
      const Radius.circular(9),
    );
    canvas.drawRRect(rect, Paint()..color = bgColor);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, rect.top + 2.5),
    );
  }

  Offset _getNodePosition(
    Offset center,
    RelationshipNode node,
    double graphRadius,
  ) {
    return Offset(
      center.dx + node.relativePosition.dx * graphRadius,
      center.dy + node.relativePosition.dy * graphRadius,
    );
  }

  void _drawDashedPath(Canvas canvas, Path path, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double distance = 0.0;
      const dashLength = 5.0;
      const dashSpace = 4.0;
      while (distance < metric.length) {
        final next = min(distance + dashLength, metric.length);
        final segment = metric.extractPath(distance, next);
        canvas.drawPath(segment, paint);
        distance += dashLength + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant RelationshipGraphPainter oldDelegate) {
    return oldDelegate.selectedNode != selectedNode ||
        oldDelegate.patientName != patientName ||
        oldDelegate.nodes != nodes ||
        oldDelegate.edges != edges ||
        oldDelegate.animationProgress != animationProgress;
  }
}
