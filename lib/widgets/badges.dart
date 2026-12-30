import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';

const _year = [Color(0xFF2A78C4), Color(0xFF0A5FB4), Color(0xFF083B73), Color(0xFF1B1F24)];
const _yearTint = [Color(0xFFE9F3FC), Color(0xFFDCEBFA), Color(0xFFD3E0F0), Color(0xFFE2E4E8)];
Color _semesterInk(int n) => C.isDark ? const Color(0xFFBBD9F6) : semesterColor(n);
Color _semesterTint(int n) => C.isDark ? const Color(0xFF1D3A59) : _yearTint[(n.clamp(1, 8) - 1) ~/ 2];
Color semesterColor(int n) => _year[(n.clamp(1, 8) - 1) ~/ 2];

Color roleColor(Role r) => switch (r) { Role.student => C.blue, Role.teacher => C.teal, Role.alumni => C.brown };
Color roleTint(Role r) => switch (r) { Role.student => C.tint, Role.teacher => C.tealTint, Role.alumni => C.brownTint };
String roleName(Role r) => switch (r) { Role.student => 'Student', Role.teacher => 'Teacher', Role.alumni => 'Alumni' };

enum BadgeKind { semester, alumni, alumniVerified, teacher }

/// The round badge. [t] from 0 to 1 plays the "new badge" animation.
class SutroBadge extends StatelessWidget {
  const SutroBadge(this.kind, {super.key, this.semester = 1, this.size = 64, this.t = 1});
  final BadgeKind kind;
  final int semester;
  final double size, t;

  /// The badge a member has now. A teacher gets one only after the ID check.
  static Widget? of(User u, {double size = 40}) => switch (u.role) {
        Role.student => u.semester == null ? null : SutroBadge(BadgeKind.semester, semester: u.semester!, size: size),
        Role.teacher => u.verified ? SutroBadge(BadgeKind.teacher, size: size) : null,
        Role.alumni => SutroBadge(u.verified ? BadgeKind.alumniVerified : BadgeKind.alumni, size: size),
      };

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: switch (kind) {
          BadgeKind.semester => '{0} semester badge'.trf([ordinal(semester)]),
          BadgeKind.alumni => 'Alumni badge'.tr,
          BadgeKind.alumniVerified => 'Verified alumni badge'.tr,
          BadgeKind.teacher => 'Teacher badge'.tr,
        },
        child: CustomPaint(size: Size.square(size), painter: _BadgePainter(kind, semester, t, digits('$semester'))),
      );
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(this.kind, this.n, this.t, this.label);
  final BadgeKind kind;
  final int n;
  final double t;
  final String label;

  double _part(double from, double to) => ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 70);
    const o = Offset(35, 35);
    final p = Paint()..isAntiAlias = true;
    switch (kind) {
      case BadgeKind.semester:
        c.drawCircle(o, 34, p..color = Colors.white);
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5;
        final rect = Rect.fromCircle(center: o, radius: 29);
        for (var i = 0; i < 8; i++) {
          final a = (-90 + i * 45 + 5) * pi / 180, w = 35 * pi / 180;
          c.drawArc(rect, a, w, false, ring..color = const Color(0xFFD3D6DA));
          if (i < n) c.drawArc(rect, a, w * _part(i * .08, i * .08 + .18), false, ring..color = n > 6 ? const Color(0xFFF09A00) : semesterColor(n));
        }
        c.save();
        c.translate(35, 35);
        c.scale(Curves.easeOutBack.transform(_part(.08 * n, min(1, .08 * n + .36))));
        c.drawCircle(Offset.zero, 22, p..color = semesterColor(n));
        final tp = TextPainter(text: TextSpan(text: label, style: const TextStyle(fontFamily: 'AnekBangla', fontSize: 29, fontWeight: FontWeight.w700, color: Colors.white, height: 1)), textDirection: TextDirection.ltr)..layout();
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2 + 1));
        c.restore();
      case BadgeKind.teacher:
        c.drawCircle(o, 34, p..color = Colors.white);
        c.drawCircle(o, 31, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = C.tealFill);
        c.drawCircle(o, 25, p..color = C.tealFill);
        final book = Path()
          ..moveTo(34, 26)..relativeCubicTo(-4, -3, -10, -3.5, -14, -2.5)..lineTo(20, 45)..relativeCubicTo(4, -1, 10, -.5, 14, 2.5)..close()
          ..moveTo(36, 26)..relativeCubicTo(4, -3, 10, -3.5, 14, -2.5)..lineTo(50, 45)..relativeCubicTo(-4, -1, -10, -.5, -14, 2.5)..close();
        c.drawPath(book, p..color = Colors.white);
      case BadgeKind.alumni || BadgeKind.alumniVerified:
        final v = kind == BadgeKind.alumniVerified;
        if (v) {
          final k = Curves.easeOutBack.transform(_part(0, .4));
          final edge = Path();
          for (var i = 0; i < 16; i++) {
            final a = i * pi / 8, b = (i + .5) * pi / 8, d = (i + 1) * pi / 8;
            if (i == 0) edge.moveTo(35 + 31 * cos(a) * k, 35 + 31 * sin(a) * k);
            edge.quadraticBezierTo(35 + 37.5 * cos(b) * k, 35 + 37.5 * sin(b) * k, 35 + 31 * cos(d) * k, 35 + 31 * sin(d) * k);
          }
          edge.close();
          c.drawPath(edge, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..strokeJoin = StrokeJoin.round..color = Colors.white);
          c.drawPath(edge, p..color = C.navy);
        } else {
          c.drawCircle(o, 34, p..color = Colors.white);
          c.drawCircle(o, 31, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFF09A00));
        }
        c.drawCircle(o, 25, p..color = C.gold);
        c.save();
        // The cap flies up, turns once and lands.
        final f = _part(.05, .85);
        if (f < 1 && f > 0) {
          c.translate(35, 35 - 44 * sin(pi * f));
          c.rotate(2 * pi * f);
          c.translate(-35, -35);
        }
        _cap(c);
        c.restore();
        if (v) {
          c.save();
          c.translate(56, 56);
          c.scale(Curves.easeOutBack.transform(_part(.6, 1)));
          c.drawCircle(Offset.zero, 12.5, p..color = Colors.white);
          c.drawCircle(Offset.zero, 10.5, p..color = C.blueFill);
          c.drawPath(Path()..moveTo(-5, .2)..relativeLineTo(3.6, 3.6)..relativeLineTo(6.6, -7), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.8..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = Colors.white);
          c.restore();
        }
    }
  }

  void _cap(Canvas c) {
    final p = Paint()..color = C.inkFixed;
    c.drawPath(Path()..moveTo(35, 23)..lineTo(16, 32)..relativeLineTo(19, 9)..relativeLineTo(19, -9)..close(), p);
    c.drawPath(Path()..moveTo(24.5, 38)..relativeLineTo(0, 7)..relativeCubicTo(5, 4.5, 16, 4.5, 21, 0)..relativeLineTo(0, -7)..lineTo(35, 43)..close(), p);
    c.drawLine(const Offset(51, 33.5), const Offset(51, 44), Paint()..color = C.inkFixed..strokeWidth = 2.5..strokeCap = StrokeCap.round);
    c.drawCircle(const Offset(51, 45.5), 2.3, p);
  }

  @override
  bool shouldRepaint(_BadgePainter o) => o.t != t || o.n != n || o.kind != kind || o.label != label;
}

/// Blue tick for official places and checked details.
class VerifiedTick extends StatelessWidget {
  const VerifiedTick({super.key, this.size = 16});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(label: 'Verified'.tr, child: Icon(Icons.verified, size: size, color: C.blue));
}

/// Small label beside a name: "5th sem", "Teacher", or "Alumni" with the verified badge.
class RoleTag extends StatelessWidget {
  const RoleTag(this.user, {super.key});
  final User user;
  @override
  Widget build(BuildContext context) {
    final n = user.semester;
    if (user.role == Role.student && n != null) return TagLabel('{0} sem'.trf([ordinal(n)]), _semesterInk(n), _semesterTint(n));
    final tag = TagLabel(roleName(user.role).tr, roleColor(user.role), roleTint(user.role));
    if (user.role != Role.alumni || !user.verified) return tag;
    return Row(mainAxisSize: MainAxisSize.min, children: [tag, const SizedBox(width: 6), const SutroBadge(BadgeKind.alumniVerified, size: 20)]);
  }
}

class TagLabel extends StatelessWidget {
  const TagLabel(this.text, this.color, this.tint, {super.key});
  final String text;
  final Color color, tint;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 3),
        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(4)),
        child: Text(text, maxLines: 1, style: TextStyle(fontSize: 12, height: 1.1, fontWeight: FontWeight.w600, color: color)),
      );
}

/// Confetti that bursts from the middle and stays on screen.
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.t, this.seed);
  final double t;
  final int seed;
  @override
  void paint(Canvas c, Size s) {
    final r = Random(seed);
    const colors = [C.gold, Color(0xFF8FE3D6), Colors.white, Color(0xFF5AA7EE)];
    final from = Offset(s.width / 2, s.height * .34);
    for (var i = 0; i < 60; i++) {
      final to = Offset(12 + r.nextDouble() * (s.width - 24), 40 + r.nextDouble() * s.height * .42), delay = r.nextDouble() * .35, turn = r.nextDouble() * pi;
      if ((to.dx - s.width / 2).abs() < s.width * .27 && to.dy > s.height * .15) continue;
      final k = Curves.easeOutCubic.transform(((t - .2 - delay) / .45).clamp(0.0, 1.0));
      if (k == 0) continue;
      final at = Offset.lerp(from, to, k)!;
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(turn - (1 - k) * 7);
      c.scale(.2 + .8 * k);
      final p = Paint()..color = colors[i % 4];
      if (i % 3 == 0) {
        c.drawCircle(Offset.zero, 5, p);
      } else {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 7, height: 15), const Radius.circular(2)), p);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter o) => o.t != t;
}
