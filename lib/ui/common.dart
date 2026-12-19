import 'package:material_ui/material_ui.dart';
import '../core/state.dart';

const blue = Color(0xff2578ff);
const night = Color(0xff090b0f);
const sky = Color(0xff77b3ff);

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 62});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: MarkPainter()),
  );
}

class MarkPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(24),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff449dff), Color(0xff1149ec)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      c.drawPath(
        Path()
          ..moveTo(17, 31)
          ..lineTo(17, 24)
          ..quadraticBezierTo(17, 18, 23, 18)
          ..lineTo(31, 18),
        line,
      );
      c.translate(100, 0);
      c.rotate(1.57079632679);
    }
    final pin = Path()
      ..moveTo(50, 79)
      ..cubicTo(43, 71, 27, 56, 27, 43)
      ..arcToPoint(const Offset(73, 43), radius: const Radius.circular(23))
      ..cubicTo(73, 56, 57, 71, 50, 79)
      ..close();
    c.drawPath(pin, Paint()..color = Colors.white);
    c.drawCircle(
      const Offset(50, 43),
      13,
      Paint()..color = const Color(0xff1138ae),
    );
    c.drawCircle(const Offset(50, 43), 8, Paint()..color = blue);
    c.drawCircle(const Offset(54, 39), 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(MarkPainter old) => false;
}

void notice(BuildContext c, String message) {
  if (c.mounted) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }
}

Future<bool> confirm(
  BuildContext c,
  AppState a,
  String title,
  String body,
  String yes, {
  String? no,
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(no ?? a.t('Cancel', 'रद्द करें')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

Future<void> push(BuildContext c, Widget page) =>
    Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

class Section extends StatelessWidget {
  const Section(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 16, 8),
    child: Text(
      title.toUpperCase(),
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.3,
        fontSize: 12,
      ),
    ),
  );
}
