import 'package:material_ui/material_ui.dart';

/// Small painted figures. Each one replaces a sentence with a shape the eye
/// reads faster: how much of the term is already decided, how today's register
/// is split, and which days of the week carry a lesson. No stock art, no
/// network images, nothing that needs a licence.

/// Gradebook: the term as one bar, decided against still to come.
class WeightFigure extends StatelessWidget {
  const WeightFigure({
    super.key,
    required this.decided,
    required this.remaining,
    required this.colour,
    required this.track,
    required this.label,
  });

  final double decided;
  final double remaining;
  final Color colour;
  final Color track;
  final String label;

  @override
  Widget build(BuildContext context) {
    final total = decided + remaining;
    final fraction = total <= 0 ? 0.0 : (decided / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: CustomPaint(
              painter: _BarPainter(fraction: fraction, filled: colour, rest: track),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: colour.withValues(alpha: 0.85)),
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.fraction, required this.filled, required this.rest});
  final double fraction;
  final Color filled;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas.drawRRect(r, Paint()..color = rest);
    final w = size.width * fraction;
    if (w <= 0) return;
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, size.height), Paint()..color = filled);
    // Hatch the decided part so it reads as banked rather than as a value.
    final hatch = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < w; x += 6) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        hatch,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.fraction != fraction || old.filled != filled || old.rest != rest;
}

/// Attendance: today as one row of states, in the order the register lists them.
class RegisterFigure extends StatelessWidget {
  const RegisterFigure({
    super.key,
    required this.counts,
    required this.colours,
    required this.label,
  });

  final List<int> counts;
  final List<Color> colours;
  final String label;

  @override
  Widget build(BuildContext context) {
    final total = counts.fold<int>(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: CustomPaint(
              painter: _StatesPainter(counts: counts, colours: colours),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < counts.length; i++) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: colours[i], shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                '${counts[i]}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colours[i],
                ),
              ),
              const SizedBox(width: 10),
            ],
            if (total == 0)
              Text(label, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ],
    );
  }
}

class _StatesPainter extends CustomPainter {
  _StatesPainter({required this.counts, required this.colours});
  final List<int> counts;
  final List<Color> colours;

  @override
  void paint(Canvas canvas, Size size) {
    final total = counts.fold<int>(0, (a, b) => a + b);
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    if (total == 0) {
      canvas.drawRRect(r, Paint()..color = colours.first.withValues(alpha: 0.15));
      return;
    }
    canvas.save();
    canvas.clipRRect(r);
    var x = 0.0;
    for (var i = 0; i < counts.length; i++) {
      final w = size.width * counts[i] / total;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, w, size.height),
        Paint()..color = colours[i],
      );
      x += w;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StatesPainter old) => true;
}

/// Lesson planner: seven days as cells, the ones with a lesson filled, today
/// outlined, so the shape of the week is visible before any text is read.
class WeekFigure extends StatelessWidget {
  const WeekFigure({
    super.key,
    required this.counts,
    required this.todayIndex,
    required this.colour,
    required this.track,
    required this.names,
  });

  final List<int> counts;
  final int todayIndex;
  final Color colour;
  final Color track;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final maxCount = counts.fold<int>(0, (a, b) => a > b ? a : b);
    return Row(
      children: [
        for (var i = 0; i < counts.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 26,
                  decoration: BoxDecoration(
                    color: counts[i] == 0
                        ? track
                        : colour.withValues(alpha: 0.35 + 0.5 * counts[i] / (maxCount == 0 ? 1 : maxCount)),
                    borderRadius: BorderRadius.circular(6),
                    border: i == todayIndex
                        ? Border.all(color: colour, width: 1.6)
                        : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  names[i],
                  textDirection: TextDirection.rtl,
                  // 9px put the three dots of ث and the dot of ح into one blur,
                  // and a reader then sees the neighbouring letter. The label
                  // has to be legible at 1x or it is a claim about a glyph
                  // nobody can check.
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i == todayIndex ? FontWeight.w800 : FontWeight.w500,
                    color: colour.withValues(alpha: i == todayIndex ? 1 : 0.6),
                  ),
                ),
              ],
            ),
          ),
          if (i != counts.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}
