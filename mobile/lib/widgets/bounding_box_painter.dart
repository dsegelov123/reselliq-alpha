import 'package:flutter/material.dart';
import '../screens/scanner_screen.dart';

class BoundingBoxPainter extends CustomPainter {
  final List<TrackedObject> trackedObjects;
  final Size imageSize;
  final Size previewSize;

  BoundingBoxPainter({
    required this.trackedObjects,
    required this.imageSize,
    required this.previewSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    for (final object in trackedObjects) {
      final rect = Rect.fromLTRB(
        object.boundingBox.left * scaleX,
        object.boundingBox.top * scaleY,
        object.boundingBox.right * scaleX,
        object.boundingBox.bottom * scaleY,
      );

      final color = _getColorForState(object.state);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = color;

      // Draw the main box
      canvas.drawRect(rect, paint);
      
      // Background fill based on ROI
      if (object.state == ObjectState.identified) {
        final fillPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = color.withOpacity(0.15);
        canvas.drawRect(rect, fillPaint);
      }

      // Draw "Corner Brackets"
      _drawCorners(canvas, rect, color);

      // Draw Value Label
      if (object.state == ObjectState.identified && object.roi != null) {
        _drawLabel(canvas, rect, "VAL: £${object.roi!.toInt()}", color);
      } else if (object.state == ObjectState.identifying) {
        _drawLabel(canvas, rect, "IDENTIFYING...", Colors.amber);
      }
    }
  }

  Color _getColorForState(ObjectState state) {
    switch (state) {
      case ObjectState.detected:
        return Colors.white54;
      case ObjectState.identifying:
        return Colors.amber;
      case ObjectState.identified:
        return Colors.greenAccent;
      case ObjectState.failed:
        return Colors.redAccent;
    }
  }

  void _drawLabel(Canvas canvas, Rect rect, String text, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: " $text ",
        style: TextStyle(
          color: Colors.black,
          backgroundColor: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(rect.left, rect.top - 15));
  }

  void _drawCorners(Canvas canvas, Rect rect, Color color) {
    final cornerPaint = Paint()
      ..color = color
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    const length = 15.0;

    // Top Left
    canvas.drawLine(Offset(rect.left, rect.top), Offset(rect.left + length, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.top), Offset(rect.left, rect.top + length), cornerPaint);

    // Top Right
    canvas.drawLine(Offset(rect.right, rect.top), Offset(rect.right - length, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.top), Offset(rect.right, rect.top + length), cornerPaint);

    // Bottom Left
    canvas.drawLine(Offset(rect.left, rect.bottom), Offset(rect.left + length, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.bottom), Offset(rect.left, rect.bottom - length), cornerPaint);

    // Bottom Right
    canvas.drawLine(Offset(rect.right, rect.bottom), Offset(rect.right - length, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.bottom), Offset(rect.right, rect.bottom - length), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
