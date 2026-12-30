import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/sample/sample_seed.dart' show face, pic;
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightBars,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: C.night),
          child: SafeArea(
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(children: [
                const Spacer(),
                const SutroMark(250, dark: true),
                const Text('Sutro', style: TextStyle(fontSize: 52, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -1)),
                const Text('সূত্র', style: TextStyle(fontSize: 22, height: 1.5)),
                const Spacer(),
                if (s.status == SessionStatus.offline) ...[
                  Text('No internet connection. Check it and try again.'.tr, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  SButton('Try again'.tr, s.boot, kind: Btn.white),
                ] else
                  Text('Connecting polytechnic generations'.tr),
                const SizedBox(height: 48),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: darkBars,
        child: Scaffold(
          body: Column(children: [
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * .41).clamp(220, 380),
              child: Stack(fit: StackFit.expand, children: [
                AppImage(pic('campus'), label: 'Polytechnic campus'.tr),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 14,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 12, children: [for (final k in ['sadia', 'kamrul', 'nusrat']) ExcludeSemantics(child: Avatar(User({'id': 0, 'name': '', 'avatar_url': face(k)}), size: 84, ring: Colors.white, ringWidth: 4))]),
                ),
              ]),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: FormPage(fill: true, children: [
                  H1('Your campus stays with you'.tr),
                  Text('Ask a senior, find your batch, and hear from teachers after you leave the classroom.'.tr, style: const TextStyle(fontSize: 17, height: 1.45, color: C.muted)),
                  Row(spacing: 8, children: [for (final r in Role.values) TagLabel(roleName(r).tr, roleColor(r), roleTint(r))]),
                  const Spacer(),
                  SButton('Create account'.tr, () => context.push('/signup')),
                  SButton('Log in'.tr, () => context.push('/login'), kind: Btn.outline),
                  Muted('Students, teachers and alumni each get their own badge.'.tr, align: TextAlign.center),
                ]),
              ),
            ),
          ]),
        ),
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>(), _email = TextEditingController(), _roll = TextEditingController(), _password = TextEditingController();
  String _by = 'email';

  @override
  void dispose() {
    for (final c in [_email, _roll, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    await context.session.login(_by, (_by == 'email' ? _email : _roll).text.trim(), _password.text);
    TextInput.finishAutofillContext();
  }

  Future<void> _google() async {
    try {
      if (!await context.session.google() && mounted) {
        context.toast('This Google account is new here. Choose who you are to finish.'.tr);
        context.push('/signup');
      }
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled && mounted) context.toast('Google login did not work. Try again or use your email.'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session, google = s.loginWith('google'), both = s.loginWith('email') && s.loginWith('roll');
    if (!both) _by = s.loginWith('roll') ? 'roll' : 'email';
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: darkBars,
        child: Scaffold(
          body: SafeArea(
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: FormPage(fill: true, children: [
                  const Row(children: [SutroMark(52), SizedBox(width: 6), Text('Sutro', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: C.navy, height: 1, letterSpacing: -.6))]),
                  H1('Log in'.tr),
                  if (google) AsyncButton('Continue with Google'.tr, _google, kind: Btn.plain, leading: Image.asset('assets/brand/google.png', width: 20, height: 20)),
                  if (google) Row(children: [const Expanded(child: Divider()), Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Muted('or use your account'.tr)), const Expanded(child: Divider())]),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: C.border, width: 1.5)),
                    child: Column(children: [
                      if (both) TabsRow(const {'email': 'Email', 'roll': 'Roll number'}, _by, (v) => setState(() => _by = v)),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(spacing: 14, children: [
                          if (_by == 'email')
                            Field('Email address'.tr, _email, key: const ValueKey('email'), hint: 'you@example.com', icon: LucideIcons.mail, type: TextInputType.emailAddress, validate: emailRule, autofill: const [AutofillHints.email])
                          else
                            Field('Board roll number'.tr, _roll, key: const ValueKey('roll'), hint: '6 digit roll'.tr, icon: LucideIcons.hash, type: TextInputType.number, maxLength: 6, validate: rollRule, help: 'The roll printed on your BTEB registration card.'.tr),
                          Field('Password'.tr, _password, hint: 'Your password'.tr, icon: LucideIcons.lock, password: true, validate: required_, autofill: const [AutofillHints.password], action: TextInputAction.done),
                        ]),
                      ),
                    ]),
                  ),
                  Align(alignment: Alignment.centerRight, child: LinkText('Forgot password?'.tr, () => context.push('/forgot'))),
                  AsyncButton('Log in'.tr, _login),
                  if (AppConfig.useSample) _demo(),
                  const Spacer(),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [Text('New here?'.tr, style: const TextStyle(color: C.muted)), LinkText('Create account'.tr, () => context.push('/signup'))]),
                ]),
              ),
            ),
          ),
        ),
      );
  }

  /// Quick logins for the sample version. They vanish once an API address is set.
  Widget _demo() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.grey, borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
          Muted('Sample version: open the app as'.tr),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (label, email) in [('Student', 'tanvir.cst@example.com'), ('Alumni', 'rafiul.civil@example.com'), ('Teacher', 'kamrul.mech@example.com')])
              SButton.small(label.tr, () => context.attempt(() => context.session.login('email', email, 'campus2026')), kind: Btn.plain),
          ]),
        ]),
      );
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _form = GlobalKey<FormState>(), _login = TextEditingController(), _code = TextEditingController(), _password = TextEditingController();
  String? _sentTo;

  @override
  void initState() {
    super.initState();
    _login.text = context.session.me?.email ?? '';
  }

  @override
  void dispose() {
    for (final c in [_login, _code, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final to = await context.repos.auth.forgot(_login.text.trim());
    if (mounted) setState(() => _sentTo = to);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await context.repos.auth.reset(_login.text.trim(), _code.text, _password.text);
    if (!mounted) return;
    context.toast('Your new password is saved.'.tr);
    context.canPop() ? context.pop() : context.go('/login');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Reset password'.tr),
        body: Form(
          key: _form,
          child: FormPage(children: [
            if (_sentTo == null) ...[
              Text('Enter your email or roll number. We send a reset code to the email on that account.'.tr, style: const TextStyle(fontSize: 17, height: 1.45)),
              Field('Email or roll number'.tr, _login, hint: 'you@example.com or 6 digit roll'.tr, key: const ValueKey('login'), icon: LucideIcons.userRound, validate: required_),
              AsyncButton('Send reset code'.tr, _send),
            ] else ...[
              Note(LucideIcons.mailCheck, 'Code sent to {0}. It works for 10 minutes.'.trf([_sentTo]), bg: C.tealTint, fg: C.tealInk),
              Field('6 digit code'.tr, _code, key: const ValueKey('code'), hint: '000000', type: TextInputType.number, maxLength: 6, validate: (v) => v.length == 6 ? null : 'The code has 6 digits'),
              Field('New password'.tr, _password, hint: 'Write a new password'.tr, key: const ValueKey('new'), password: true, help: 'At least 8 characters.'.tr, validate: passwordRule),
              AsyncButton('Save new password'.tr, _save),
            ],
          ]),
        ),
      );
}
