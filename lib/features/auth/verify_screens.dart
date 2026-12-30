import 'dart:async';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import 'signup_screens.dart';

class VerifyHubScreen extends StatelessWidget {
  const VerifyHubScreen({super.key});

  Widget _task(IconData icon, String title, String sub, bool done, String cta, VoidCallback go) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.border, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Row(spacing: 14, children: [
            Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: done ? C.tealTint : C.tint), child: Icon(done ? LucideIcons.check : icon, color: done ? C.teal : C.blue)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title.tr, size: 18), Muted(sub, size: 15)])),
          ]),
          if (!done) SButton(cta.tr, go, h: 46),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final left = (me.emailVerified ? 0 : 1) + (me.rollVerified ? 0 : 1);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkBars,
      child: Scaffold(
        body: SafeArea(
          child: FormPage(fill: true, children: [
            const Row(children: [SutroMark(46), SizedBox(width: 6), Text('Sutro', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: C.navy, height: 1))]),
            Row(spacing: 14, children: [Avatar(me, size: 64), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H1('Hi, {0}'.trf([me.firstName])), Muted((left == 2 ? 'Two checks before you join your campus.' : left == 1 ? 'One check left before you join your campus.' : 'Both checks are done.').tr, size: 16)]))]),
            _task(LucideIcons.mail, 'Verify your email', me.email, me.emailVerified, 'Send code', () {
              context.attempt(context.repos.auth.sendEmailCode);
              context.push('/verify/email');
            }),
            _task(LucideIcons.hash, 'Verify your roll number', "Matched with your institute's list".tr, me.rollVerified, 'Check my roll', () => context.push('/verify/roll')),
            Note(LucideIcons.shieldCheck, 'Posting, chat and groups open once both checks are done. This keeps fake accounts out.'.tr, iconColor: C.teal),
            const Spacer(),
            if (left == 0) SButton('Go to my feed'.tr, () => context.go('/home')),
            SButton('Log out'.tr, context.session.logout, kind: Btn.quiet),
          ]),
        ),
      ),
    );
  }
}

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  int _wait = 0;
  Timer? _timer;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _again() async {
    if (!await context.attempt(context.repos.auth.sendEmailCode) || !mounted) return;
    setState(() => _wait = 60);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || --_wait <= 0) t.cancel();
      if (mounted) setState(() {});
    });
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) return setState(() => _error = 'The code has 6 digits');
    final s = context.session, go = GoRouter.of(context);
    try {
      final me = await context.repos.auth.verifyEmail(_code.text);
      s.setMe(me);
      switch (me.role) {
        case Role.student: go.go(me.rollVerified ? '/home' : '/verify/roll');
        case Role.teacher: go.go(me.verified ? '/home' : '/verify/pending');
        case Role.alumni: go.go('/alumni/welcome');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'This code is not right. Check your email again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final color = roleColor(me.role), student = me.role == Role.student;
    return Scaffold(
      appBar: TopBar('Verify email'.tr, onBack: () => context.canPop() ? context.pop() : student ? context.go('/verify') : context.session.logout()),
      body: FormPage(children: [
        StepBar(3, student ? 4 : 3, 'email', color: color),
        Align(alignment: Alignment.centerLeft, child: Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle, color: roleTint(me.role)), child: Icon(LucideIcons.mailOpen, size: 38, color: color))),
        H1('Enter the 6 digit code'.tr),
        Text.rich(TextSpan(style: const TextStyle(color: C.muted), children: [TextSpan(text: '${'We sent it to'.tr} '), TextSpan(text: me.email, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink))])),
        CodeBoxes(_code, _focus, onChanged: () => setState(() => _error = null)),
        if (_error != null) Text(_error!.tr, style: const TextStyle(color: C.red, fontSize: 15)),
        if (AppConfig.useSample) Muted('Sample version: any 6 digits work, except 000000.'.tr),
        if (_wait == 0)
          Align(alignment: Alignment.centerLeft, child: LinkText('Send code again'.tr, _again))
        else
          Row(spacing: 8, children: [const Icon(LucideIcons.check, size: 20, color: C.teal), Expanded(child: Text('New code sent. You can ask again in {0} seconds.'.trf([_wait]), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w600)))]),
      ]),
      bottomNavigationBar: Footer(children: [AsyncButton('Verify email'.tr, _verify)]),
    );
  }
}

/// Six boxes over one hidden input, so paste and SMS autofill work.
class CodeBoxes extends StatelessWidget {
  const CodeBoxes(this.controller, this.focus, {super.key, required this.onChanged});
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 60,
        child: Stack(children: [
          ExcludeSemantics(
            child: AnimatedBuilder(
              animation: Listenable.merge([controller, focus]),
              builder: (_, _) => Row(spacing: 8, children: [
                for (var i = 0; i < 6; i++)
                  Expanded(
                    child: Container(
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: focus.hasFocus && i == controller.text.length.clamp(0, 5) ? C.blue : C.border, width: focus.hasFocus && i == controller.text.length.clamp(0, 5) ? 2.5 : 1.5)),
                      child: Text(i < controller.text.length ? controller.text[i] : '', textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2)),
                    ),
                  ),
              ]),
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0.01,
              child: TextField(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                showCursor: false,
                expands: true,
                maxLines: null,
                onChanged: (_) => onChanged(),
                decoration: InputDecoration(labelText: '6 digit code'.tr, border: InputBorder.none),
              ),
            ),
          ),
        ]),
      );
}

class VerifyRollScreen extends StatefulWidget {
  const VerifyRollScreen({super.key});
  @override
  State<VerifyRollScreen> createState() => _VerifyRollScreenState();
}

class _VerifyRollScreenState extends State<VerifyRollScreen> {
  final _form = GlobalKey<FormState>();
  late final _roll = TextEditingController(text: context.session.me?.roll), _reg = TextEditingController();

  @override
  void dispose() {
    _roll.dispose();
    _reg.dispose();
    super.dispose();
  }

  Future<void> _match() async {
    if (!_form.currentState!.validate()) return;
    final s = context.session, go = GoRouter.of(context);
    final me = await context.repos.auth.verifyRoll(_roll.text.trim(), _reg.text.trim());
    s.setMe(me);
    go.go(me.canEnter ? '/verified' : '/verify');
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return Scaffold(
      appBar: TopBar('Verify roll number'.tr, onBack: () => context.canPop() ? context.pop() : context.go('/verify')),
      body: Form(
        key: _form,
        child: FormPage(children: [
          const StepBar(4, 4, 'roll number'),
          H1('Match your roll with the institute'.tr),
          Text('Use the same details as your registration card.'.tr, style: const TextStyle(color: C.muted)),
          AnimatedBuilder(
            animation: Listenable.merge([_roll, _reg]),
            builder: (_, _) => Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: C.tealTint, borderRadius: BorderRadius.circular(12)),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: C.tealInk, fontSize: 15, height: 1.5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                  Text('Registration card'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Row(spacing: 14, children: [
                    Avatar(me, size: 62, square: true),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${'Name'.tr}: ${me.name}'),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(3)), child: Text('${'Roll'.tr}: ${_roll.text.isEmpty ? '......' : _roll.text}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink))),
                        Text('${'Registration'.tr}: ${_reg.text.isEmpty ? '..........' : _reg.text}'),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
          Field('Board roll number'.tr, _roll, hint: '6 digit roll'.tr, icon: LucideIcons.hash, type: TextInputType.number, maxLength: 6, validate: rollRule),
          Field('Registration number'.tr, _reg, hint: 'Number on your registration card'.tr, icon: LucideIcons.idCard, type: TextInputType.number, maxLength: 12, validate: (v) => v.length >= 6 ? null : 'Write the registration number from your card'),
        ]),
      ),
      bottomNavigationBar: Footer(children: [
        AsyncButton('Match my roll'.tr, _match),
        SButton('My roll is not matching'.tr, () => context.push('/verify/card'), kind: Btn.quiet, h: 44),
      ]),
    );
  }
}

/// Photo box used for ID cards: dashed when empty, the picture when chosen.
class CardPhotoBox extends StatelessWidget {
  const CardPhotoBox(this.file, this.onPick, {super.key, required this.title, required this.sub, this.height = 200});
  final XFile? file;
  final ValueChanged<XFile> onPick;
  final String title, sub;
  final double height;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: title,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final f = await pickPhoto(context);
            if (f != null) onPick(f);
          },
          child: file != null
              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: AppImage(localUrl(file!), height: height, width: double.infinity))
              : CustomPaint(
                  painter: DashedBorder(),
                  child: SizedBox(height: height, width: double.infinity, child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [const Icon(LucideIcons.camera, size: 36, color: C.blue), Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), Muted(sub, align: TextAlign.center)])),
                ),
        ),
      );
}

String localUrl(XFile f) => f.path.startsWith('blob:') || f.path.startsWith('http') ? f.path : 'file:${f.path}';

class DashedBorder extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(1), const Radius.circular(12)));
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = C.border;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        c.drawPath(m.extractPath(d, d + 6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// Roll not in the list (student) or teacher ID: an admin checks a photo by hand.
class SendCardScreen extends StatefulWidget {
  const SendCardScreen({super.key});
  @override
  State<SendCardScreen> createState() => _SendCardScreenState();
}

class _SendCardScreenState extends State<SendCardScreen> {
  XFile? _photo;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = context.session, r = context.repos, go = GoRouter.of(context);
    final m = await r.media.send(_photo!, 'document');
    s.setMe(await r.auth.sendReview(purpose: s.me!.role == Role.teacher ? 'teacher' : 'roll', documentType: 'id', mediaId: m.id, roll: s.me!.roll, note: _note.text.trim()));
    go.go('/verify/pending');
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return Scaffold(
      appBar: TopBar('Send your ID card'.tr),
      body: FormPage(children: [
        if (me.role == Role.student) Note(LucideIcons.circleAlert, 'Roll {0} is not in the list your institute gave us. An admin can check it by hand.'.trf([digits(me.roll)]), bg: C.brownTint, fg: const Color(0xFF6B3300)),
        CardPhotoBox(_photo, (f) => setState(() => _photo = f), title: 'Add a photo of your card'.tr, sub: 'Student ID or registration card, JPG or PNG'.tr, height: 210),
        Field('Note for the admin'.tr, _note, optional: true, lines: 3, hint: 'For example: my roll changed after readmission'.tr),
        Muted('Usually checked within 24 hours. Only admins see this photo.'.tr, size: 15),
      ]),
      bottomNavigationBar: Footer(children: [_photo == null ? SButton('Add a photo first'.tr, null) : AsyncButton('Send for review'.tr, _send)]),
    );
  }
}

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});
  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  late final Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _check({bool say = false}) async {
    final s = context.session, go = GoRouter.of(context);
    try {
      await s.reloadMe();
    } catch (_) {
      if (!say) return;
      rethrow;
    }
    if (s.me?.canEnter ?? false) {
      go.go('/verified');
    } else if (say && mounted) {
      context.toast('Not checked yet. We will tell you as soon as it is done.'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final no = me.review == 'rejected';
    Widget line(IconData i, String t, Color c) => ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Row(spacing: 12, children: [Icon(i, size: 23, color: c), Expanded(child: Text(t.tr, style: const TextStyle(fontWeight: FontWeight.w600)))]));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkBars,
      child: Scaffold(
        body: SafeArea(
          child: FormPage(fill: true, children: [
            const Spacer(),
            Center(child: Container(width: 112, height: 112, decoration: BoxDecoration(shape: BoxShape.circle, color: no ? C.redTint : C.brownTint), child: Icon(no ? LucideIcons.circleAlert : LucideIcons.hourglass, size: 52, color: no ? C.red : C.brown))),
            H1((no ? 'Your card was not accepted' : 'An admin is checking your ID').tr, align: TextAlign.center),
            if (no && me.reviewReason.isNotEmpty) Note(LucideIcons.messageSquareText, me.reviewReason, bg: C.redTint, fg: const Color(0xFF7D141B)),
            Text((no ? 'The photo may be unclear or the details did not match. Send a clear photo and we check again.' : 'You get an email and a notification as soon as it is approved.').tr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: C.muted)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line, width: 1.5)),
              child: Column(children: [
                line(me.emailVerified ? LucideIcons.circleCheck : LucideIcons.circleDashed, 'Email verified', me.emailVerified ? C.teal : C.brown),
                line(LucideIcons.circleCheck, 'ID sent', C.teal),
                line(no ? LucideIcons.circleAlert : LucideIcons.circleDashed, 'Admin review', no ? C.red : C.brown),
              ]),
            ),
            const Spacer(),
            if (AppConfig.useSample)
              AsyncButton('See approved screen'.tr, () async {
                await context.repos.api.post('/me/review/approve');
                await _check();
              }, kind: Btn.outline)
            else
              AsyncButton('Check again'.tr, () => _check(say: true), kind: Btn.outline),
            SButton('Send a different photo'.tr, () => context.push('/verify/card'), kind: Btn.quiet),
            SButton('Log out'.tr, context.session.logout, kind: Btn.quiet, h: 44),
          ]),
        ),
      ),
    );
  }
}

class VerifiedScreen extends StatelessWidget {
  const VerifiedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final place = [me.institute, '{0} Technology'.trf([me.technology.tr])].join(', ');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightBars,
      child: Scaffold(
        backgroundColor: C.navy,
        body: SafeArea(
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: FormPage(fill: true, center: true, children: [
              const Spacer(),
              Stack(clipBehavior: Clip.none, children: [Avatar(me, size: 136, ring: C.gold, ringWidth: 6), Positioned(right: -6, bottom: -6, child: SutroBadge.of(me, size: 62) ?? const SizedBox())]),
              H1('You are verified'.tr, size: 32, color: Colors.white, align: TextAlign.center),
              Text(
                me.role == Role.student
                    ? 'Email and roll number {0} both match. You are in {1}. This is your {2} semester badge.'.trf([digits(me.roll), place, ordinal(me.semester ?? 1)])
                    : 'An admin checked your ID. You are in {0}. This is your teacher badge.'.trf([place]),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, height: 1.45),
              ),
              const Spacer(),
              SButton('Set up my profile'.tr, () => context.go('/setup'), kind: Btn.white, wide: true),
            ]),
          ),
        ),
      ),
    );
  }
}

const allSkills = ['Flutter', 'Laravel', 'AutoCAD', 'PLC', 'Networking', 'Graphics', 'Welding', 'Surveying', 'Electronics', 'Lathe work'];

class SkillPicker extends StatelessWidget {
  const SkillPicker(this.chosen, this.onChanged, {super.key});
  final Set<String> chosen;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in {...allSkills, ...chosen})
          SButton.small(s.tr, () {
            chosen.contains(s) ? chosen.remove(s) : chosen.add(s);
            onChanged();
          }, icon: chosen.contains(s) ? LucideIcons.check : LucideIcons.plus, kind: chosen.contains(s) ? Btn.primary : Btn.plain),
      ]);
}

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});
  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  late final _me = context.session.me!;
  late final _headline = TextEditingController(text: _me.headline), _about = TextEditingController(text: _me.about);
  late final _skills = _me.skills.toSet();

  @override
  void dispose() {
    _headline.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final f = await pickPhoto(context, maxSide: 1080);
    if (f == null || !mounted) return;
    final r = context.repos, s = context.session;
    await context.attempt(() async => s.setMe(await r.auth.update({'avatar_id': (await r.media.send(f, 'image')).id})));
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me ?? _me;
    return Scaffold(
      appBar: TopBar('Set up profile'.tr, back: false, actions: [LinkText('Skip'.tr, () => context.go('/home')), const SizedBox(width: 10)]),
      body: FormPage(children: [
        Row(spacing: 16, children: [
          Stack(clipBehavior: Clip.none, children: [
            Avatar(me, size: 92),
            Positioned(right: -8, bottom: -8, child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white), padding: const EdgeInsets.all(3), child: IconBtn(LucideIcons.camera, 'Change photo', _photo, color: Colors.white, bg: C.blue, size: 20))),
          ]),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(me.name, size: 21), Muted(me.subtitle)])),
        ]),
        Field('Headline'.tr, _headline, hint: 'For example: CSE student, learning Laravel'.tr, help: 'One line under your name.'.tr, maxLength: 120),
        Field('About you'.tr, _about, hint: 'What do you study, work on or like?'.tr, lines: 3, maxLength: 600),
        FieldLabel('Skills'.tr),
        SkillPicker(_skills, () => setState(() {})),
      ]),
      bottomNavigationBar: Footer(children: [
        AsyncButton('Go to my feed'.tr, () async {
          final s = context.session, go = GoRouter.of(context);
          s.setMe(await context.repos.auth.update({'headline': _headline.text.trim(), 'about': _about.text.trim(), 'skills': _skills.toList()}));
          go.go('/home');
        }),
      ]),
    );
  }
}
