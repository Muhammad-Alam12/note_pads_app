import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const chartPalette = <Color>[
  Color(0xFF1F2B4D),
  Color(0xFFE9A23B),
  Color(0xFFC4553B),
  Color(0xFF3E8E5E),
  Color(0xFF3A7FA0),
  Color(0xFFB0558F),
  Color(0xFF5B5BA8),
  Color(0xFFD97A3A),
  Color(0xFF7A9A3C),
  Color(0xFF8E8064),
  Color(0xFF2F6F6A),
  Color(0xFFA2624A),
  Color(0xFF6C7A99),
];

/// Donut chart of values.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.values, this.center});
  final List<double> values;
  final Widget? center;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: CustomPaint(
      painter: _DonutPainter(values, Theme.of(context).colorScheme.surfaceContainerHighest),
      child: Center(child: center),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.empty);
  final List<double> values;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0.0, (s, v) => s + v);
    final stroke = size.width * 0.14;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, p..color = empty);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2;
      canvas.drawArc(rect, start, sweep, false, p..color = chartPalette[i % chartPalette.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.values != values;
}

/// Simple vertical bar chart with labels.
class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.values, required this.labels, this.color, this.height = 140});
  final List<double> values;
  final List<String> labels;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = values.isEmpty ? 1.0 : math.max(1.0, values.reduce(math.max));
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: values[i] / maxV,
                        child: Container(
                          decoration: BoxDecoration(
                            color: (color ?? cs.primary).withValues(alpha: values[i] == 0 ? 0.15 : 0.85),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(labels[i], style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
