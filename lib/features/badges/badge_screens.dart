import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/session.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../feed/create_post.dart';

/// Badge that plays its animation once. People who turned animations off see the final badge.
class PlayBadge extends StatelessWidget {
  const PlayBadge(this.kind, {super.key, this.semester = 1, this.size = 196});
  final BadgeKind kind;
  final int semester;
  final double size;
  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? SutroBadge(kind, semester: semester, size: size)
      : TweenAnimationBuilder(tween: Tween(begin: 0.0, end: 1.0), duration: const Duration(milliseconds: 1500), builder: (_, t, _) => SutroBadge(kind, semester: semester, size: size, t: t));
}

/// Navy page with the badge, confetti and a message that rises in.
class _Celebration extends StatefulWidget {
  const _Celebration({super.key, required this.badge, required this.title, required this.body, required this.buttons, required this.seed});
  final Widget badge;
  final String title, body;
  final List<Widget> buttons;
  final int seed;
  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value == 0) MediaQuery.disableAnimationsOf(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightBars,
        child: Scaffold(
          backgroundColor: C.navy,
          body: AnimatedBuilder(
            animation: _c,
            builder: (_, child) {
              final up = Curves.easeOut.transform(((_c.value - .45) / .25).clamp(0.0, 1.0));
              return CustomPaint(
                painter: ConfettiPainter(_c.value, widget.seed),
                child: SafeArea(
                  child: FormPage(fill: true, gap: 0, center: true, children: [
                    const Spacer(),
                    child!,
                    const SizedBox(height: 26),
                    Opacity(
                      opacity: up,
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - up)),
                        child: Column(spacing: 12, children: [H1(widget.title, size: 32, color: Colors.white, align: TextAlign.center), Text(widget.body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.45, color: Colors.white))]),
                      ),
                    ),
                    const Spacer(),
                    ...[for (final b in widget.buttons) Padding(padding: const EdgeInsets.only(top: 10), child: b)],
                  ]),
                ),
              );
            },
            child: widget.badge,
          ),
        ),
      );
}

void _share(BuildContext context, String text) {
  final router = GoRouter.of(context)..go('/home');
  router.push('/create', extra: CreateArgs(text: text));
}

class SemesterUpScreen extends StatelessWidget {
  const SemesterUpScreen(this.semester, {super.key});
  final int semester;
  @override
  Widget build(BuildContext context) {
    final n = semester.clamp(1, 8), me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return _Celebration(
      key: ValueKey(n),
      seed: n,
      badge: PlayBadge(BadgeKind.semester, semester: n),
      title: 'Congratulations, {0}'.trf([me.firstName]),
      body: '${'You are now in the {0} semester.'.trf([ordinal(n)])}\n${n == 8 ? 'This is your last semester.'.tr : n == 7 ? '1 more semester to your diploma.'.tr : '{0} more semesters to your diploma.'.trf([8 - n])}',
      buttons: [
        SButton('Share with friends'.tr, () => _share(context, 'I am now in the {0} semester!'.trf([ordinal(n)])), kind: Btn.white, wide: true),
        SButton('Go to my feed'.tr, () => context.go('/home'), kind: Btn.ghost, wide: true),
      ],
    );
  }
}

class AlumniUpScreen extends StatelessWidget {
  const AlumniUpScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return _Celebration(
      seed: 11,
      badge: const PlayBadge(BadgeKind.alumni, size: 200),
      title: 'Diploma complete, {0}'.trf([me.firstName]),
      body: '8 semesters done. You are now alumni of {0}, and your new badge is on your profile.'.trf([me.institute]),
      buttons: [
        SButton('Get verified alumni badge'.tr, () => context.push('/alumni/verify'), kind: Btn.white, wide: true),
        SButton('Share with friends'.tr, () => _share(context, 'Diploma complete! I am now alumni of {0}.'.trf([me.institute])), kind: Btn.ghost, wide: true),
        SButton('Go to my feed'.tr, () => context.go('/home'), kind: Btn.quiet, wide: true, color: Colors.white, h: 44),
      ],
    );
  }
}

class AlumniVerifiedScreen extends StatelessWidget {
  const AlumniVerifiedScreen({super.key});
  @override
  Widget build(BuildContext context) => _Celebration(
        seed: 5,
        badge: const PlayBadge(BadgeKind.alumniVerified, size: 190),
        title: 'You are verified alumni'.tr,
        body: 'An admin matched your card. Your new badge now shows on your profile, posts and chats.'.tr,
        buttons: [SButton('Go to my feed'.tr, () => context.go('/home'), kind: Btn.white, wide: true)],
      );
}

class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  Widget _row(BadgeKind k, String title, String sub) => Padding(padding: const EdgeInsets.only(top: 12), child: Row(spacing: 14, children: [SutroBadge(k, size: 62), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title.tr), Muted(sub.tr)]))]));

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final n = me.semester, next = me.nextSemesterAt;
    return Scaffold(
      backgroundColor: C.grey,
      appBar: TopBar('Badges'.tr),
      body: ListView(children: [
        Container(
          color: C.navy,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(spacing: 16, children: [
            SutroBadge.of(me, size: 92) ?? const SizedBox(),
            Expanded(
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Bold(switch (me.role) { Role.student => '{0} semester'.trf([ordinal(n ?? 1)]), Role.teacher => 'Teacher'.tr, Role.alumni => (me.verified ? 'Verified alumni' : 'Alumni').tr }, size: 20),
                  if (me.role == Role.student && next != null)
                    Text((n == 8 ? 'You become alumni on {0}. It changes by itself.' : 'Next badge on {0}. It changes by itself.').trf([longDate(next)]), style: const TextStyle(fontSize: 15)),
                  if (me.role == Role.alumni && !me.verified) Padding(padding: const EdgeInsets.only(top: 8), child: SButton.small('Get verified badge'.tr, () => context.push('/alumni/verify'), kind: Btn.white)),
                ]),
              ),
            ),
          ]),
        ),
        gap8,
        Section(title: 'Student, one badge each semester'.tr, children: [
          const SizedBox(height: 14),
          for (final from in [1, 5])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                for (var i = from; i < from + 4; i++)
                  Expanded(
                    child: InkWell(
                      // Members can replay the badges they already earned.
                      onTap: AppConfig.useSample || (me.role == Role.student && i <= (n ?? 0)) ? () => context.push('/semester/$i') : null,
                      child: Column(spacing: 5, children: [SutroBadge(BadgeKind.semester, semester: i), Text(ordinal(i), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))]),
                    ),
                  ),
              ]),
            ),
        ]),
        gap8,
        Section(title: 'Alumni'.tr, children: [
          InkWell(onTap: AppConfig.useSample ? () => context.push('/alumni/up') : null, child: _row(BadgeKind.alumni, 'Alumni', 'After the 8th semester, or when you join as alumni')),
          _row(BadgeKind.alumniVerified, 'Verified alumni', 'When an admin has checked your card'),
        ]),
        gap8,
        Section(title: 'Teacher'.tr, children: [_row(BadgeKind.teacher, 'Teacher', 'When an admin has checked your teacher ID')]),
        const SizedBox(height: 24),
      ]),
    );
  }
}
