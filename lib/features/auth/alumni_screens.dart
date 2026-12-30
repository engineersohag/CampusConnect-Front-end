import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/session.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../badges/badge_screens.dart';
import 'verify_screens.dart';

/// First screen for new alumni: the normal badge now, the verified badge if they want it.
class AlumniWelcomeScreen extends StatelessWidget {
  const AlumniWelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkBars,
      child: Scaffold(
        body: SafeArea(
          child: FormPage(fill: true, children: [
            const Spacer(),
            const Center(child: PlayBadge(BadgeKind.alumni, size: 150)),
            H1('Welcome back, {0}'.trf([me.firstName]), align: TextAlign.center),
            Text('You now have the alumni badge. Everyone can see that you passed from {0} in {1}.'.trf([me.institute, digits('${me.passingYear ?? ''}')]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: C.muted)),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.border, width: 1.5)),
              child: Row(spacing: 14, children: [const SutroBadge(BadgeKind.alumniVerified), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold('Want the verified badge?'.tr, size: 17), Muted('Send your roll and one card photo. Students trust verified alumni more.'.tr, size: 15)]))]),
            ),
            const Spacer(),
            SButton('Verify my profile'.tr, () => context.push('/alumni/verify')),
            SButton('Later'.tr, () => context.go('/setup'), kind: Btn.quiet),
          ]),
        ),
      ),
    );
  }
}

class AlumniVerifyScreen extends StatefulWidget {
  const AlumniVerifyScreen({super.key});
  @override
  State<AlumniVerifyScreen> createState() => _AlumniVerifyScreenState();
}

class _AlumniVerifyScreenState extends State<AlumniVerifyScreen> {
  static const _docs = [('registration', LucideIcons.idCard, 'Registration card'), ('student_id', LucideIcons.contact, 'Student ID card'), ('certificate', LucideIcons.scrollText, 'Diploma certificate'), ('marksheet', LucideIcons.fileText, 'Marksheet')];
  final _form = GlobalKey<FormState>();
  late final _roll = TextEditingController(text: context.session.me?.roll);
  String _doc = 'registration';
  XFile? _photo;

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final s = context.session, r = context.repos;
    final m = await r.media.send(_photo!, 'document');
    s.setMe(await r.auth.sendReview(purpose: 'alumni', documentType: _doc, mediaId: m.id, roll: _roll.text.trim()));
  }

  Widget _tile((String, IconData, String) d) {
    final on = d.$1 == _doc;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? C.brownTint : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: on ? C.brown : C.border, width: on ? 2 : 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: () => setState(() => _doc = d.$1), child: Container(constraints: const BoxConstraints(minHeight: 58), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Row(spacing: 10, children: [Icon(d.$2, size: 22, color: on ? C.brown : C.muted), Expanded(child: Text(d.$3.tr, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25)))]))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return Scaffold(
      appBar: TopBar('Get verified badge'.tr),
      body: me.review == 'pending'
          ? FormPage(children: [
              const SizedBox(height: 50),
              Center(child: Container(width: 112, height: 112, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.brownTint), child: const Icon(LucideIcons.hourglass, size: 52, color: C.brown))),
              H1('Your card is with an admin'.tr, align: TextAlign.center),
              Text('Keep using the app with your alumni badge. We notify you when the verified badge is ready.'.tr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: C.muted)),
              if (AppConfig.useSample)
                AsyncButton('See approved screen'.tr, () async {
                  final s = context.session, go = GoRouter.of(context);
                  await context.repos.api.post('/me/review/approve');
                  await s.repos.auth.celebrationSeen();
                  await s.reloadMe();
                  go.go('/alumni/verified');
                }, kind: Btn.outline),
              SButton('Go to my feed'.tr, () => context.go('/home'), kind: Btn.quiet),
            ])
          : Form(
              key: _form,
              child: FormPage(gap: 14, children: [
                if (me.review == 'rejected') Note(LucideIcons.circleAlert, 'The last photo was not accepted. Send a clear one and we check again.'.tr, bg: C.redTint, fg: const Color(0xFF7D141B)),
                Row(spacing: 14, children: [const SutroBadge(BadgeKind.alumniVerified), Expanded(child: Text('Send one photo. Your account keeps working while an admin checks it.'.tr))]),
                Field('Board roll number'.tr, _roll, hint: '6 digit roll'.tr, icon: LucideIcons.hash, type: TextInputType.number, maxLength: 6, optional: true, validate: rollOptional, help: 'Forgot it? Leave this empty, the photo is enough.'.tr),
                FieldLabel('Which card do you have?'.tr),
                Row(spacing: 12, children: [_tile(_docs[0]), _tile(_docs[1])]),
                Row(spacing: 12, children: [_tile(_docs[2]), _tile(_docs[3])]),
                CardPhotoBox(_photo, (f) => setState(() => _photo = f), title: 'Add a photo'.tr, sub: 'Only admins can see it'.tr, height: 170),
                _photo == null ? SButton('Add a photo first'.tr, null) : AsyncButton('Send for review'.tr, _send),
              ]),
            ),
    );
  }
}
