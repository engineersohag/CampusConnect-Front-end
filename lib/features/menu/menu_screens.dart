import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../groups/group_screens.dart' show PlaceRow;
import '../shell.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    return Scaffold(
      backgroundColor: C.grey,
      appBar: TopBar('Menu'.tr),
      bottomNavigationBar: const SutroNav(null),
      body: ListView(children: [
        Material(
          color: C.card,
          child: InkWell(
            onTap: () => context.push('/me'),
            child: Padding(padding: const EdgeInsets.all(16), child: Row(spacing: 14, children: [Avatar(me, size: 64), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(me.name, size: 19), Muted('See your profile'.tr, size: 15)])), Icon(LucideIcons.chevronRight, size: 20, color: C.muted)])),
          ),
        ),
        gap8,
        Section(children: [
          MenuLine(LucideIcons.graduationCap, 'Alumni directory'.tr, () => context.push('/alumni')),
          MenuLine(LucideIcons.messagesSquare, 'Groups'.tr, () => context.go('/groups')),
          MenuLine(LucideIcons.building2, 'Communities'.tr, () => context.push('/communities')),
          MenuLine(LucideIcons.squarePlay, 'Videos'.tr, () => context.push('/videos')),
          MenuLine(LucideIcons.calendarDays, 'Events'.tr, () => context.push('/events')),
          MenuLine(LucideIcons.messageCircle, 'Chats'.tr, () => context.push('/chats')),
          MenuLine(LucideIcons.award, 'Badges'.tr, () => context.push('/badges')),
          MenuLine(LucideIcons.bookmark, 'Saved posts'.tr, () => context.push('/saved')),
        ]),
        gap8,
        Section(children: [
          MenuLine(LucideIcons.settings, 'Settings and privacy'.tr, () => context.push('/settings')),
          MenuLine(LucideIcons.moon, 'Theme'.tr, () => showSheet<void>(context, (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                H1('Theme'.tr, size: 20),
                for (final e in themeModes.entries)
                  ChoiceTile(switch (e.key) { 'light' => LucideIcons.sun, 'dark' => LucideIcons.moon, _ => LucideIcons.smartphone }, e.value.tr, '', themeMode.value == e.key, () {
                    Navigator.pop(c);
                    context.session.setTheme(e.key);
                  }),
              ])), sub: themeModes[themeMode.value]!.tr),
          MenuLine(LucideIcons.circleQuestionMark, 'Help and community rules'.tr, () => context.push('/help')),
          MenuLine(LucideIcons.logOut, 'Log out'.tr, () async {
            if (await confirm(context, title: 'Log out of Sutro?'.tr, body: 'You need your password to come back.'.tr, yes: 'Log out'.tr) && context.mounted) await context.session.logout();
          }, color: C.red),
        ]),
        Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 4, children: [const SutroMark(34), Muted('Sutro version {0}'.trf([digits('1.0')]))])),
      ]),
    );
  }
}

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  String _type = 'all';
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Saved posts'.tr),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(color: C.card, shape: Border(bottom: BorderSide(color: C.line)), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: ChipsRow(const {'all': 'All', 'video': 'Videos', 'post': 'Posts'}, _type, (v) => setState(() => _type = v), pad: 16))),
          Expanded(
            child: Loader<Page<Post>>(
              key: ValueKey(_type),
              load: () => context.repos.posts.list('/me/saved', query: _type == 'all' ? null : {'type': _type}),
              builder: (context, p, reload) => p.items.isEmpty
                  ? ListView(children: [EmptyState(LucideIcons.bookmark, 'Nothing saved yet'.tr, sub: 'Use the three dots on a post to save it.'.tr)])
                  : ListView(children: [
                      gap8,
                      Section(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), children: [
                        for (final x in p.items) _row(x, reload),
                      ]),
                    ]),
            ),
          ),
        ]),
      );

  Widget _row(Post x, Future<void> Function() reload) {
    final m = x.media.firstOrNull, video = m?.isVideo ?? false;
    return PlaceRow(
      key: ValueKey(x.id),
      cover: m == null ? x.author.avatar : video ? m.thumb : m.url,
      title: video && m!.title.isNotEmpty ? m.title : x.text,
      sub: (video ? 'Video by {0}' : 'Post by {0}').trf([x.author.name]),
      onTap: () => context.push(video ? '/video/${m!.id}' : '/post/${x.id}'),
      trailing: IconBtn(LucideIcons.bookmarkMinus, 'Remove from saved', () => context.attempt(() async { await context.repos.posts.save(x.id, false); await reload(); }), color: C.muted),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>(), me = s.me;
    if (me == null) return const Scaffold();
    Widget set(String k, String t, {String? sub}) => SwitchLine(t.tr, s.settings[k] == true, (v) => context.attempt(() => s.setSetting(k, v)), sub: sub?.tr);
    Widget detail(IconData i, String t, String v, bool ok) => ConstrainedBox(constraints: const BoxConstraints(minHeight: 56), child: Row(spacing: 14, children: [Icon(i, size: 23), Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(t.tr), Muted('$v, ${(ok ? 'verified' : 'not verified').tr}')])), if (ok) const VerifiedTick(size: 20)]));
    return Scaffold(
      backgroundColor: C.grey,
      appBar: TopBar('Settings and privacy'.tr),
      body: ListView(children: [
        Section(title: 'Account'.tr, children: [
          detail(LucideIcons.mail, 'Email', me.email, me.emailVerified),
          if (me.roll.isNotEmpty) detail(LucideIcons.hash, 'Roll number', digits(me.roll), me.rollVerified),
          MenuLine(LucideIcons.keyRound, 'Change password'.tr, () => showPasswordSheet(context, me.email)),
        ]),
        gap8,
        Section(title: 'Theme'.tr, children: [const SizedBox(height: 10), ValueListenableBuilder(valueListenable: themeMode, builder: (_, mode, _) => ChipsRow(themeModes, mode, s.setTheme, pad: 0))]),
        gap8,
        Section(title: 'Notifications'.tr, children: [set('notify_messages', 'Messages'), set('notify_comments', 'Comments and mentions'), set('notify_groups', 'Every group post')]),
        gap8,
        Section(title: 'Privacy and data'.tr, children: [set('only_connections_message', 'Only connections can message me'), set('video_wifi_only', 'Play videos on Wi-Fi only'), MenuLine(LucideIcons.ban, 'Blocked people'.tr, () => context.push('/blocked'))]),
        gap8,
        Section(title: 'Ads'.tr, children: [set('personal_ads', 'Ads picked for me', sub: 'When this is off you still see a few ads, but Google does not use your interests.')]),
        gap8,
        Section(title: 'Language'.tr, children: [const SizedBox(height: 10), ChipsRow(const {'en': 'English', 'bn': 'বাংলা'}, Lang.code.value, s.setLanguage, pad: 0)]),
        gap8,
        Section(children: [
          SButton('Delete my account'.tr, () async {
            if (!await confirm(context, title: 'Delete your account?'.tr, body: 'Your profile, posts, comments and chats will be removed. You cannot undo this.'.tr, yes: 'Delete my account'.tr) || !context.mounted) return;
            await context.attempt(s.deleteAccount);
          }, kind: Btn.danger, h: 46),
        ]),
        const SizedBox(height: 24),
      ]),
    );
  }
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Blocked people'.tr),
        body: Loader<List<User>>(
          load: () => context.repos.people.blocked(),
          builder: (context, l, reload) => l.isEmpty
              ? EmptyState(LucideIcons.ban, 'You have not blocked anyone'.tr, sub: 'To block someone, open their profile and tap the three dots.'.tr)
              : ListView(children: [
                  gap8,
                  Section(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), children: [
                    for (final u in l)
                      PersonRow(u, key: ValueKey(u.id), link: false, trailing: AsyncButton('Unblock'.tr, () async {
                        final bus = context.bus;
                        await context.repos.people.block(u.id, false);
                        bus..bump('posts')..bump('network');
                        await reload();
                      }, small: true, kind: Btn.outline)),
                  ]),
                ]),
        ),
      );
}

/// Same steps as "Forgot password": a code goes to the member's email.
void showPasswordSheet(BuildContext context, String email) => showSheet<void>(context, (_) => _PasswordSheet(email));

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet(this.email);
  final String email;
  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _form = GlobalKey<FormState>(), _code = TextEditingController(), _new = TextEditingController();
  String? _to;

  @override
  void dispose() {
    _code.dispose();
    _new.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.repos.auth;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        H2('Change password'.tr),
        if (_to == null) ...[
          Text('We send a code to {0} first.'.trf([widget.email])),
          AsyncButton('Send code'.tr, () async { final t = await auth.forgot(widget.email); if (mounted) setState(() => _to = t); }),
        ] else ...[
          Field('6 digit code'.tr, _code, hint: '000000', type: TextInputType.number, maxLength: 6, validate: (v) => v.length == 6 ? null : 'The code has 6 digits'),
          Field('New password'.tr, _new, hint: 'Write a new password'.tr, password: true, help: 'At least 8 characters.'.tr, validate: passwordRule),
          AsyncButton('Save new password'.tr, () async {
            if (!_form.currentState!.validate()) return;
            await auth.reset(widget.email, _code.text, _new.text);
            if (!context.mounted) return;
            Navigator.pop(context);
            context.toast('Your new password is saved.'.tr);
          }),
        ],
      ]),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Help and community rules'.tr),
        body: ListView(children: [
          Section(title: 'Community rules'.tr, children: [
            for (final (i, t) in const [
              'Use your real name and your own roll number or ID.',
              'Be polite. No bullying, threats or hate.',
              'Do not ask for money or share fake job offers.',
              'Post only photos and videos you may share.',
              'Report anything that looks wrong. An admin checks every report.',
            ].indexed)
              Padding(padding: const EdgeInsets.only(top: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: C.tint), child: Text(num_(i + 1), style: TextStyle(height: 1, fontWeight: FontWeight.w700, color: C.blue))), Expanded(child: Text(t.tr))])),
          ]),
          gap8,
          Section(title: 'Common questions'.tr, children: [
            for (final (q, a) in const [
              ('When does my semester badge change?', 'By itself, every six months, on the date set by the admins.'),
              ('My roll number does not match. What now?', 'Send a photo of your ID card from the roll page. An admin checks it, usually within 24 hours.'),
              ('How do alumni get the verified badge?', 'Open your profile, tap Verify, and send your roll number and one card photo.'),
              ('How big can a video be?', 'You see the limit where you choose the video. MP4 and MOV work. If your internet drops, the upload continues later.'),
            ])
              Padding(padding: const EdgeInsets.only(top: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(q.tr), Text(a.tr, style: TextStyle(fontSize: 15, color: C.muted))])),
          ]),
          const SizedBox(height: 24),
        ]),
      );
}
