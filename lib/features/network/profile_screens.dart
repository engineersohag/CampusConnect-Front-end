import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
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
import '../auth/verify_screens.dart' show SkillPicker;
import '../feed/post_card.dart';
import '../feed/post_feed.dart';
import '../shell.dart';
import 'connect_button.dart';

/// Cover, picture with the badge, name and headline. The same on every profile.
class ProfileTop extends StatelessWidget {
  const ProfileTop(this.user, {super.key, required this.buttons, required this.onMore});
  final User user;
  final Widget buttons;
  final VoidCallback onMore;

  String get _status => switch (user.role) {
        Role.student => '{0} semester'.trf([ordinal(user.semester ?? 1)]),
        Role.teacher => user.position.isEmpty ? 'Teacher'.tr : user.position.tr,
        Role.alumni => (user.verified ? 'Verified alumni' : 'Alumni').tr,
      };

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 112 + top,
        child: Stack(fit: StackFit.expand, children: [
          user.cover == null ? Container(decoration: const BoxDecoration(gradient: C.night)) : AppImage(user.cover),
          Positioned(left: 8, top: top + 6, child: IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back(), color: Colors.white, bg: C.scrim)),
          Positioned(right: 8, top: top + 6, child: IconBtn(LucideIcons.ellipsis, 'More options', onMore, color: Colors.white, bg: C.scrim)),
        ]),
      ),
      Section(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
        Row(spacing: 14, children: [
          Stack(clipBehavior: Clip.none, children: [Avatar(user, size: 92), Positioned(right: -8, bottom: -6, child: SutroBadge.of(user, size: 42) ?? const SizedBox())]),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H1(user.name, size: 22), Padding(padding: const EdgeInsets.only(top: 3), child: Text(_status, style: TextStyle(fontWeight: FontWeight.w600, color: roleColor(user.role)))), Muted(user.connections == 1 ? '1 connection'.tr : '{0} connections'.trf([user.connections]))])),
        ]),
        if (user.headline.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(user.headline)),
        const SizedBox(height: 12),
        buttons,
      ]),
    ]);
  }
}

class ExperienceRow extends StatelessWidget {
  const ExperienceRow(this.icon, this.title, this.place, this.note, {super.key});
  final IconData icon;
  final String title, place, note;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(6)), child: Icon(icon, size: 23, color: C.blue)),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title), if (place.isNotEmpty) Text(place, style: const TextStyle(fontSize: 15, height: 1.35)), if (note.isNotEmpty) Muted(digits(note))])),
        ]),
      );
}

List<Widget> _workAndSchool(User u) => [
      if (u.work.isNotEmpty) ...[Section(title: 'Work'.tr, children: [for (final w in u.work) ExperienceRow(LucideIcons.briefcase, w.title, w.place, w.period)]), gap8],
      if (u.education.isNotEmpty) ...[Section(title: 'Education'.tr, children: [for (final e in u.education) ExperienceRow(LucideIcons.graduationCap, e.title, e.place, e.period)]), gap8],
    ];

Widget _skills(User u) => Section(title: 'Skills'.tr, children: [
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final s in u.skills) Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(18)), child: Text(s.tr, style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: C.navyInk)))]),
    ]);

/// Another member's profile.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen(this.id, {super.key});
  final int id;

  void _more(BuildContext context, User u) => showSheet<void>(
        context,
        (c) => Column(children: [
          MenuLine(LucideIcons.link, 'Copy profile link'.tr, () {
            Navigator.pop(c);
            Clipboard.setData(ClipboardData(text: '${AppConfig.shareBaseUrl}/profile/$id'));
            context.toast('Link copied'.tr);
          }, arrow: false),
          MenuLine(u.muted ? LucideIcons.bell : LucideIcons.bellOff, (u.muted ? 'Unmute {0}' : 'Mute {0}').trf([u.name]), () async {
            Navigator.pop(c);
            if (await context.attempt(() => context.repos.people.mute(id, !u.muted)) && context.mounted) {
              context.bus..bump('profile')..bump('posts');
              context.toast((u.muted ? '{0} is not muted now' : '{0} is muted').trf([u.name]));
            }
          }, sub: 'They will not know'.tr, arrow: false),
          MenuLine(LucideIcons.ban, 'Block {0}'.trf([u.name]), () async {
            Navigator.pop(c);
            if (!await confirm(context, title: 'Block {0}?'.trf([u.name]), body: 'You will not see each other or send messages. Your connection ends. They are not told.'.tr, yes: 'Block'.tr) || !context.mounted) return;
            final people = context.repos.people, bus = context.bus;
            if (!await context.attempt(() => context.posts.removeAuthor(id, () => people.block(id, true)))) return;
            bus..bump('network')..bump('stories')..bump('posts');
            if (!context.mounted) return;
            context.toast('{0} is blocked'.trf([u.name]));
            context.back();
          }, sub: 'You can undo this in Settings'.tr, color: C.red, arrow: false),
          MenuLine(LucideIcons.flag, 'Report this account'.tr, () {
            Navigator.pop(c);
            showReport(context, (why) => context.repos.people.report(id, why));
          }, color: C.red, arrow: false),
        ]),
      );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: pageBars,
        child: Scaffold(
          backgroundColor: C.grey,
          bottomNavigationBar: const SutroNav(1),
          body: StatusShade(cover: 112, child: Loader<User>(
            load: () => context.repos.people.one(id),
            topics: const ['profile', 'network'],
            waiting: const Center(child: Busy()),
            builder: (context, u, reload) => PostFeed(
              '/users/$id/posts',
              onRefresh: reload,
              header: [
                ProfileTop(
                  u,
                  onMore: () => _more(context, u),
                  buttons: Row(spacing: 8, children: [Expanded(child: ConnectButton(u, big: true)), Expanded(child: SButton('Message'.tr, () => openChatWith(context, u), kind: Btn.outline, h: 46, wide: true))]),
                ),
                gap8,
                if (u.path.isNotEmpty) ...[_Path([context.session.me!, ...u.path, u]), gap8],
                if (u.about.isNotEmpty) ...[Section(title: 'About'.tr, children: [Padding(padding: const EdgeInsets.only(top: 6), child: Text(u.about))]), gap8],
                ..._workAndSchool(u),
                if (u.skills.isNotEmpty) ...[_skills(u), gap8],
                _PhotoStrip(id),
              ],
            ),
          )),
        ),
      );
}

/// Three coloured threads from me to this person, through people we both know.
class _Path extends StatelessWidget {
  const _Path(this.people);
  final List<User> people;
  @override
  Widget build(BuildContext context) => Section(title: 'How you are connected'.tr, children: [
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, u) in people.indexed) ...[
            if (i > 0) Expanded(child: SizedBox(height: 52, child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 4, children: [for (final c in [C.blue, C.teal, const Color(0xFFF09A00)]) Container(height: 3, color: c)]))),
            SizedBox(width: 78, child: Column(spacing: 4, children: [Avatar(u, size: 52), Text(i == 0 ? 'You'.tr : u.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.3))])),
          ],
        ]),
      ]);
}

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});
  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  String _tab = 'post';

  Widget _badgeStrip(Me me) {
    if (me.role == Role.student && me.semester != null) {
      final n = me.semester!, at = me.nextSemesterAt;
      return Material(
        color: C.card,
        child: InkWell(
          onTap: () => context.push('/badges'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(spacing: 14, children: [
              SutroBadge(BadgeKind.semester, semester: n, size: 56),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold('{0} of 8 semesters'.trf([n])), if (at != null) Muted(n == 8 ? 'You become alumni on {0}'.trf([longDate(at)]) : '{0} semester starts on {1}'.trf([ordinal(n + 1), longDate(at)]))])),
              Icon(LucideIcons.chevronRight, size: 20, color: C.muted),
            ]),
          ),
        ),
      );
    }
    if (me.role != Role.alumni || me.verified) return const SizedBox();
    final wait = me.review == 'pending';
    return Container(
      color: C.brownTint,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(spacing: 14, children: [
        const SutroBadge(BadgeKind.alumniVerified, size: 58),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold((wait ? 'Your card is with an admin' : 'Get your verified badge').tr), Muted((wait ? 'We notify you when it is ready.' : 'Send your roll and one card photo').tr, color: C.pick(0xFF5B2C00, 0xFFF5CFA0))])),
        if (!wait) SButton.small('Verify'.tr, () => context.push('/alumni/verify'), kind: Btn.primary),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    if (me == null) return const Scaffold();
    final top = <Widget>[
      ProfileTop(
        me,
        onMore: () => showSheet<void>(context, (c) => Column(children: [
              MenuLine(LucideIcons.link, 'Copy profile link'.tr, () { Navigator.pop(c); Clipboard.setData(ClipboardData(text: '${AppConfig.shareBaseUrl}/profile/${me.id}')); context.toast('Link copied'.tr); }, arrow: false),
              MenuLine(LucideIcons.award, 'Badges'.tr, () { Navigator.pop(c); context.push('/badges'); }),
              MenuLine(LucideIcons.settings, 'Settings and privacy'.tr, () { Navigator.pop(c); context.push('/settings'); }),
            ])),
        buttons: Row(spacing: 8, children: [Expanded(child: SButton('Add to story'.tr, () => context.push('/story/new'), h: 46, wide: true)), Expanded(child: SButton('Edit profile'.tr, () => context.push('/me/edit'), kind: Btn.outline, h: 46, wide: true))]),
      ),
      gap8,
      _badgeStrip(me),
      gap8,
      TabsRow(const {'post': 'Posts', 'about': 'About', 'media': 'Photos'}, _tab, (v) => setState(() => _tab = v)),
      if (_tab != 'media') gap8,
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pageBars,
      child: Scaffold(
        backgroundColor: C.grey,
        bottomNavigationBar: const SutroNav(null),
        body: StatusShade(cover: 112, child: _tab == 'post'
            ? PostFeed('/users/${me.id}/posts', header: top, onRefresh: context.session.reloadMe, empty: 'Your posts will show here')
            : ListView(padding: EdgeInsets.zero, children: [
                ...top,
                if (_tab == 'about') ...[
                  if (me.about.isNotEmpty) ...[Section(title: 'About'.tr, children: [Padding(padding: const EdgeInsets.only(top: 6), child: Text(me.about))]), gap8],
                  Section(title: 'Your details'.tr, children: [
                    ExperienceRow(LucideIcons.mail, me.email, 'Only you can see this'.tr, me.emailVerified ? 'Verified'.tr : 'Not verified'.tr),
                    if (me.roll.isNotEmpty) ExperienceRow(LucideIcons.hash, '${'Roll'.tr} ${digits(me.roll)}', 'Only you and admins'.tr, me.rollVerified ? 'Verified'.tr : 'Not verified'.tr),
                    ExperienceRow(LucideIcons.school, me.institute, ['{0} Technology'.trf([me.technology.tr]), if (me.session.isNotEmpty) digits(me.session)].join(', '), ''),
                  ]),
                  gap8,
                  ..._workAndSchool(me),
                  if (me.skills.isNotEmpty) _skills(me),
                ],
                if (_tab == 'media')
                  PhotoGrid(me.id),
              ])),
      ),
    );
  }
}

/// Photos of a member in rows of three, with a button for older ones.
class PhotoGrid extends StatefulWidget {
  const PhotoGrid(this.userId, {super.key});
  final int userId;
  @override
  State<PhotoGrid> createState() => _PhotoGridState();
}

class _PhotoGridState extends State<PhotoGrid> {
  final _more = <Media>[];
  String? _next;
  bool _asked = false;

  @override
  Widget build(BuildContext context) => Loader<Page<Media>>(
        load: () => context.repos.people.photos(widget.userId),
        builder: (context, p, _) {
          final urls = [for (final m in [...p.items, ..._more]) m.url], next = _asked ? _next : p.next;
          return urls.isEmpty
              ? EmptyState(LucideIcons.image, 'No photos yet'.tr)
              : Column(children: [
                  _grid(context, urls, urls.length),
                  if (next != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: AsyncButton('See more'.tr, () async {
                        final x = await context.repos.people.photos(widget.userId, cursor: next);
                        if (mounted) setState(() { _more.addAll(x.items); _next = x.next; _asked = true; });
                      }, kind: Btn.quiet, small: true),
                    ),
                ]);
        },
      );
}

Widget _grid(BuildContext context, List<String> urls, int show) => GridView.count(shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3, children: [for (final (i, u) in urls.take(show).indexed) InkWell(onTap: () => openPhotos(context, urls, i), child: AppImage(u, label: 'Photo'.tr))]);

/// The newest photos on the profile of another member. Nothing when there are none.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip(this.id);
  final int id;
  @override
  Widget build(BuildContext context) => Loader<Page<Media>>(
        load: () => context.repos.people.photos(id),
        waiting: const SizedBox(),
        builder: (context, p, _) => p.items.isEmpty
            ? const SizedBox()
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Section(title: 'Photos'.tr, trailing: p.items.length > 3 ? LinkText('See all'.tr, () => context.push('/profile/$id/photos')) : null, children: [
                  const SizedBox(height: 10),
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: _grid(context, [for (final m in p.items) m.url], 3)),
                ]),
              ),
      );
}

class PhotosScreen extends StatelessWidget {
  const PhotosScreen(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: C.grey, appBar: TopBar('Photos'.tr), body: SingleChildScrollView(child: PhotoGrid(id)));
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final Me _me = context.session.me!;
  final _form = GlobalKey<FormState>();
  late final _c = {'name': _me.name, 'headline': _me.headline, 'about': _me.about, 'city': _me.city, 'job_title': _me.jobTitle, 'company': _me.company}.map((k, v) => MapEntry(k, TextEditingController(text: v)));
  late final _skills = _me.skills.toSet();
  late bool _work = _me.openToWork, _mentor = _me.mentoring;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _photo(String field) async {
    final f = await pickPhoto(context, maxSide: field == 'avatar_id' ? 1080 : 1920);
    if (f == null || !mounted) return;
    final r = context.repos, s = context.session;
    if (await context.attempt(() async => s.setMe(await r.auth.update({field: (await r.media.send(f, 'image')).id}))) && mounted) context.toast('Photo changed'.tr);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.session;
    s.setMe(await context.repos.auth.update({for (final e in _c.entries) e.key: e.value.text.trim(), 'skills': _skills.toList(), 'open_to_work': _work, 'open_to_mentoring': _mentor}));
    if (!mounted) return;
    context.toast('Profile saved'.tr);
    context.back();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me ?? _me, alumni = me.role == Role.alumni;
    return Scaffold(
      appBar: TopBar('Edit profile'.tr, actions: [AsyncButton('Save'.tr, _save, small: true, kind: Btn.primary), const SizedBox(width: 8)]),
      body: Form(
        key: _form,
        child: FormPage(children: [
          Stack(children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: me.cover == null ? Container(height: 110, decoration: const BoxDecoration(gradient: C.night)) : AppImage(me.cover, height: 110, width: double.infinity)),
            Positioned(right: 8, top: 8, child: IconBtn(LucideIcons.camera, 'Change cover photo', () => _photo('cover_id'), color: Colors.white, bg: C.scrim)),
          ]),
          Row(spacing: 14, children: [Avatar(me, size: 72), SButton.small('Change photo'.tr, () => _photo('avatar_id'))]),
          Field('Full name'.tr, _c['name']!, hint: 'Name on your certificate'.tr, validate: required_, maxLength: 80),
          Field('Headline'.tr, _c['headline']!, hint: 'For example: CSE student, learning Laravel'.tr, maxLength: 120),
          Field('About'.tr, _c['about']!, hint: 'What do you study, work on or like?'.tr, lines: 4, maxLength: 600),
          Field('City'.tr, _c['city']!, hint: 'For example: Dhaka'.tr, icon: LucideIcons.mapPin, maxLength: 60),
          if (alumni) Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(child: Field('Job'.tr, _c['job_title']!, hint: 'Your job title'.tr, maxLength: 60)), Expanded(child: Field('Company'.tr, _c['company']!, hint: 'Where you work'.tr, maxLength: 80))]),
          FieldLabel('Skills'.tr),
          SkillPicker(_skills, () => setState(() {})),
          Note(LucideIcons.lock, 'Roll, institute and role are verified. Ask an admin to change them.'.tr, iconColor: C.muted),
          if (me.role == Role.student) SwitchLine('Open to work'.tr, _work, (v) => setState(() => _work = v), sub: 'Alumni can see that you want an internship'.tr, bold: true),
          if (alumni) SwitchLine('Open to mentoring'.tr, _mentor, (v) => setState(() => _mentor = v), sub: 'Students can see that they may ask you for advice'.tr, bold: true),
        ]),
      ),
    );
  }
}
