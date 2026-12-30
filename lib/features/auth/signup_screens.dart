import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';

class StepBar extends StatelessWidget {
  const StepBar(this.step, this.of, this.label, {super.key, this.color});
  final int step, of;
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Row(spacing: 6, children: [for (var i = 1; i <= of; i++) Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i <= step ? color ?? C.blue : C.pick(0xFFD3D6DA, 0xFF3A424D), borderRadius: BorderRadius.circular(3))))]),
        Muted('Step {0} of {1}, {2}'.trf([step, of, label.tr])),
      ]);
}

class RoleScreen extends StatefulWidget {
  const RoleScreen({super.key});
  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  Role _role = Role.student;

  Widget _card(Role r, IconData icon, String title, String sub) {
    final on = r == _role, color = roleColor(r);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? roleTint(r) : C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? color : C.border, width: on ? 2.5 : 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _role = r),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(spacing: 14, children: [
              Container(width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, color: C.fill(color)), child: Icon(icon, size: 26, color: Colors.white)),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title.tr, size: 18), Muted(sub.tr, size: 15)])),
              Icon(on ? LucideIcons.circleCheck : LucideIcons.circle, size: 25, color: on ? color : C.border),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Create account'.tr, onBack: () => context.canPop() ? context.pop() : context.go('/welcome')),
        body: FormPage(children: [
          Muted('Step 1, who you are'.tr),
          H1('How are you part of the campus?'.tr),
          _card(Role.student, LucideIcons.graduationCap, 'Student', 'I study at a polytechnic now'),
          _card(Role.teacher, LucideIcons.bookOpen, 'Teacher', 'I teach or have taught at a polytechnic'),
          _card(Role.alumni, LucideIcons.briefcase, 'Alumni', 'I have finished my diploma'),
          Muted('Your role shows as a badge beside your name. Only an admin can change it later.'.tr),
        ]),
        bottomNavigationBar: Footer(children: [
          SButton((switch (_role) { Role.student => 'Continue as student', Role.teacher => 'Continue as teacher', Role.alumni => 'Continue as alumni' }).tr, () => context.push('/signup/${_role.name}')),
        ]),
      );
}

/// One form for the three roles. Alumni extras are optional.
class SignupScreen extends StatefulWidget {
  const SignupScreen(this.role, {super.key});
  final Role role;
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _c = {for (final k in ['name', 'roll', 'teacher_id', 'email', 'password', 'job_title', 'company']) k: TextEditingController()};
  final _pick = <String, String?>{};
  bool _agree = false;

  Role get role => widget.role;

  @override
  void initState() {
    super.initState();
    final s = context.session;
    _c['name']!.text = s.googleName ?? '';
    _c['email']!.text = s.googleEmail ?? '';
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_agree) return context.toast('Agree to the community rules first.'.tr);
    String v(String k) => _c[k]!.text.trim();
    await context.session.register({
      'role': role.name,
      'name': v('name'),
      'institute': _pick['institute'],
      'technology': _pick['technology'],
      'email': v('email'),
      if (context.session.googleToken == null) 'password': _c['password']!.text,
      if (role == Role.student) ...{'session': _pick['session'], 'roll': v('roll')},
      if (role == Role.teacher) ...{'position': _pick['position'], 'teacher_id': v('teacher_id')},
      if (role == Role.alumni) ...{'passing_year': int.parse(_pick['year']!), 'roll': v('roll'), 'job_title': v('job_title'), 'company': v('company'), 'district': _pick['district']},
    });
  }

  Widget _f(String key, String label, {IconData? icon, required String hint, String? help, bool optional = false, TextInputType? type, int? max, String? Function(String)? rule, bool password = false}) =>
      Field(label.tr, _c[key]!, icon: icon, hint: hint.tr, help: help?.tr, optional: optional, type: type, maxLength: max, validate: rule, password: password);
  Widget _p(String key, String label, List<String> options, {bool optional = false}) => Pick(label.tr, _pick[key], options, (v) => setState(() => _pick[key] = v), optional: optional);
  Widget _two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(child: a), Expanded(child: b)]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar((switch (role) { Role.student => 'Create account', Role.teacher => 'Teacher account', Role.alumni => 'Alumni account' }).tr),
        body: Loader<void>(
          load: context.session.ensureLists,
          builder: (context, _, _) {
            final s = context.session, lists = s.lists, google = s.googleToken != null;
            return Form(
              key: _form,
              child: FormPage(children: [
                StepBar(2, role == Role.student ? 4 : 3, 'your details', color: roleColor(role)),
                _f('name', 'Full name', hint: 'Name on your certificate', rule: required_),
                _p('institute', 'Institute', lists.institutes),
                _two(
                  _p('technology', 'Technology', lists.technologies),
                  switch (role) {
                    Role.student => _p('session', 'Session', lists.sessions),
                    Role.teacher => _p('position', 'Position', lists.positions),
                    Role.alumni => _p('year', 'Passing year', [for (var y = DateTime.now().year; y >= DateTime.now().year - 45; y--) '$y']),
                  },
                ),
                if (role == Role.student) _f('roll', 'Board roll number', hint: '6 digit roll', icon: LucideIcons.hash, type: TextInputType.number, max: 6, rule: rollRule, help: 'Your semester badge comes from your session.'),
                if (role == Role.teacher) _f('teacher_id', 'Teacher ID', hint: 'Number on your ID card', icon: LucideIcons.idCard, rule: required_),
                if (google)
                  Note(LucideIcons.mailCheck, s.googleEmail ?? '', bg: C.tealTint, fg: C.tealInk)
                else ...[
                  _f('email', 'Email address', hint: 'you@example.com', icon: LucideIcons.mail, type: TextInputType.emailAddress, rule: emailRule),
                  _f('password', 'Password', hint: 'Make a password', icon: LucideIcons.lock, password: true, rule: passwordRule, help: 'At least 8 characters.'),
                ],
                if (role == Role.alumni) ...[
                  const Divider(height: 1),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold('More about you'.tr, size: 18), Muted('All optional. You can add these later.'.tr, size: 15)]),
                  _f('roll', 'Board roll number', icon: LucideIcons.hash, hint: 'If you remember it', optional: true, type: TextInputType.number, max: 6, rule: rollOptional),
                  _two(_f('job_title', 'Job', hint: 'Your job title', optional: true), _f('company', 'Company', hint: 'Where you work', optional: true)),
                  _p('district', 'District', lists.districts, optional: true),
                ],
                if (role == Role.teacher)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: C.tealTint, borderRadius: BorderRadius.circular(8)),
                    child: Row(spacing: 14, children: [const SutroBadge(BadgeKind.teacher, size: 50), Expanded(child: Text('You get the teacher badge after an admin checks your ID.'.tr, style: const TextStyle(fontSize: 15)))]),
                  ),
                MergeSemantics(
                  child: InkWell(
                    onTap: () => setState(() => _agree = !_agree),
                    child: Row(children: [Checkbox(value: _agree, activeColor: C.blueFill, onChanged: (v) => setState(() => _agree = v!)), Expanded(child: Text('I agree to the community rules and privacy policy'.tr, style: const TextStyle(fontSize: 15, height: 1.35)))]),
                  ),
                ),
              ]),
            );
          },
        ),
        bottomNavigationBar: Footer(children: [AsyncButton('Create account'.tr, _submit)]),
      );
}
