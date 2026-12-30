import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../ads/ads.dart';
import '../auth/verify_screens.dart' show DashedBorder, localUrl;
import '../feed/create_post.dart';
import '../feed/home_screen.dart';
import '../feed/post_card.dart' show SharedPost;
import '../feed/post_feed.dart';
import 'place_tools.dart';

/// Group or community in a list.
class PlaceRow extends StatelessWidget {
  const PlaceRow({super.key, required this.cover, required this.title, required this.sub, required this.onTap, this.trailing});
  final String? cover;
  final String title, sub;
  final VoidCallback onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: AppImage(cover, width: 56, height: 56)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title, lines: 2), Muted(sub)])),
            const SizedBox(width: 8),
            trailing ?? Padding(padding: EdgeInsets.all(12), child: Icon(LucideIcons.chevronRight, size: 20, color: C.muted)),
          ]),
        ),
      );
}

String membersText(int n) => n == 1 ? '1 member'.tr : '{0} members'.trf([n]);

class JoinButton extends StatelessWidget {
  const JoinButton(this.group, {super.key, this.wide = false});
  final Group group;
  final bool wide;
  @override
  Widget build(BuildContext context) => AsyncButton((group.membership == 'asked' ? 'Asked' : 'Join').tr, () async {
        final bus = context.bus;
        await context.repos.groups.join(group.id);
        bus..bump('groups')..bump('group${group.id}');
      }, small: true, wide: wide, kind: group.membership == 'asked' ? Btn.plain : wide ? Btn.primary : Btn.outline);
}

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Groups'.tr, back: false, actions: [IconBtn(LucideIcons.search, 'Search groups', () => context.push('/search')), IconBtn(LucideIcons.plus, 'Create group', () => context.push('/group/new'), color: C.blue)]),
        body: Loader<(List<Group>, List<Group>)>(
          topics: const ['groups'],
          load: () async {
            final r = context.repos.groups;
            return (await r.list('mine'), await r.list('suggested'));
          },
          builder: (context, d, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: EdgeInsets.zero, children: [
              Material(
                color: C.navy,
                child: InkWell(
                  onTap: () => context.push('/communities'),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(spacing: 14, children: [const Icon(LucideIcons.building2, size: 30, color: Colors.white), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold('Communities'.tr, size: 17, color: Colors.white), Text('Whole institute and technology spaces'.tr, style: const TextStyle(fontSize: 15, color: Colors.white, height: 1.35))])), const Icon(LucideIcons.chevronRight, color: Colors.white)]),
                  ),
                ),
              ),
              gap8,
              Section(title: 'Your groups'.tr, children: [
                if (d.$1.isEmpty) EmptyState(LucideIcons.messagesSquare, 'You are not in a group yet'.tr, sub: 'Make one for your batch or project.'.tr, action: 'Create group'.tr, onAction: () => context.push('/group/new')),
                for (final g in d.$1) PlaceRow(cover: g.cover, title: g.name, sub: [membersText(g.members), if (g.newPosts > 0) '{0} new posts'.trf([g.newPosts])].join(', '), onTap: () => context.push('/group/${g.id}')),
              ]),
              gap8,
              const AdBox(AdPlace.groups),
              if (d.$2.isNotEmpty) Section(title: 'Groups you may like'.tr, children: [for (final g in d.$2) PlaceRow(key: ValueKey(g.id), cover: g.cover, title: g.name, sub: membersText(g.members), onTap: () => context.push('/group/${g.id}'), trailing: JoinButton(g))]),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      );
}

class GroupScreen extends StatefulWidget {
  const GroupScreen(this.id, {super.key});
  final int id;
  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  String _tab = 'post';

  IconData _fileIcon(String n) => n.endsWith('.xlsx') || n.endsWith('.csv') ? LucideIcons.fileSpreadsheet : n.endsWith('.mp4') || n.endsWith('.mov') ? LucideIcons.fileVideo : LucideIcons.fileText;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: pageBars,
        child: Scaffold(
          backgroundColor: C.grey,
          body: StatusShade(cover: 130, child: Loader<Group>(
            load: () => context.repos.groups.one(widget.id),
            topics: ['group${widget.id}'],
            waiting: const Center(child: Busy()),
            builder: (context, g, reload) {
              final args = CreateArgs(groupId: g.id, placeName: g.name);
              final canSee = g.joined || g.privacy == 'public';
              final header = <Widget>[
                PlaceCover(
                  cover: g.cover,
                  height: 130,
                  manages: g.manages,
                  onSave: (id) => saveGroup(context, g.id, {'cover_id': id}),
                  trailing: g.joined ? IconBtn(LucideIcons.settings, g.manages ? 'Manage group' : 'Group settings', () => context.push('/group/${g.id}/manage'), color: Colors.white, bg: C.scrim) : null,
                ),
                Section(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
                  H1(g.name, size: 22),
                  Padding(padding: const EdgeInsets.only(top: 2, bottom: 10), child: Row(spacing: 6, children: [Icon(switch (g.privacy) { 'public' => LucideIcons.globe, 'hidden' => LucideIcons.eyeOff, _ => LucideIcons.lock }, size: 15, color: C.muted), Expanded(child: Muted('${(switch (g.privacy) { 'public' => 'Public group', 'hidden' => 'Hidden group', _ => 'Private group' }).tr}, ${membersText(g.members)}'))])),
                  if (g.about.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(g.about)),
                  if (g.joined)
                    Row(spacing: 8, children: [
                      if (g.chatId != null) Expanded(child: SButton.small('Group chat'.tr, () => context.push('/chat/${g.chatId}'), icon: LucideIcons.messageCircle, kind: Btn.primary, wide: true)),
                      Expanded(child: SButton.small('Invite'.tr, () => inviteToGroup(context, g), icon: LucideIcons.userPlus, wide: true)),
                    ])
                  else
                    JoinButton(g, wide: true),
                ]),
                if (canSee) TabsRow(const {'post': 'Posts', 'files': 'Files', 'mem': 'Members'}, _tab, (v) => setState(() => _tab = v)),
                gap8,
              ];
              if (!canSee) return ListView(padding: EdgeInsets.zero, children: [...header, EmptyState(LucideIcons.lock, 'This group is private'.tr, sub: 'You see the posts after an admin lets you in.'.tr)]);
              if (_tab == 'post') return PostFeed('/groups/${g.id}/posts', onRefresh: reload, header: [...header, if (g.joined && (!g.teachersOnly || context.session.me?.role == Role.teacher || g.manages)) ...[ComposeBox(args: args), gap8]], empty: 'No posts in this group yet');
              return ListView(padding: EdgeInsets.zero, children: [
                ...header,
                if (_tab == 'files')
                  Loader<List<GroupFile>>(
                    key: const ValueKey('files'),
                    load: () => context.repos.groups.files(g.id),
                    builder: (context, files, _) => files.isEmpty
                        ? EmptyState(LucideIcons.fileText, 'No files yet'.tr)
                        : Section(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
                            for (final f in files)
                              MenuLine(_fileIcon(f.name), f.name, () => f.url.isEmpty ? context.toast('This sample file cannot be opened.'.tr) : launchUrl(Uri.parse(f.url), mode: LaunchMode.externalApplication), sub: '${fileSize(f.size)}, ${f.by}'),
                          ]),
                  )
                else
                  Loader<List<GroupMember>>(
                    key: const ValueKey('members'),
                    topics: ['group${widget.id}'],
                    load: () => context.repos.groups.members(g.id),
                    builder: (context, l, _) => Section(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), children: [for (final m in l) GroupPerson(g, m, key: ValueKey(m.user.id), sub: roleText(m))]),
                  ),
              ]);
            },
          )),
        ),
      );
}

/// Saves a change and refreshes the group everywhere.
Future<void> saveGroup(BuildContext context, int id, Json change) async {
  final bus = context.bus;
  await context.repos.groups.update(id, change);
  bus..bump('group$id')..bump('groups');
}

String roleText(GroupMember m) => switch (m.role) { 'admin' => 'Group admin'.tr, 'moderator' => 'Moderator'.tr, _ => m.user.subtitle };

/// Choose from my connections, then send the invitations.
void inviteToGroup(BuildContext context, Group g) => showSheet<void>(context, (c) => PeopleChooser(title: 'Invite people'.tr, button: 'Send invitations'.tr, onDone: (ids) async {
      await context.repos.groups.invite(g.id, ids);
      if (context.mounted) context.toast('Invitations sent'.tr);
    }));

class PeopleChooser extends StatefulWidget {
  const PeopleChooser({super.key, required this.title, required this.button, required this.onDone, this.skip = const {}});
  final String title, button;
  final Set<int> skip;
  final Future<void> Function(List<int>) onDone;
  @override
  State<PeopleChooser> createState() => _PeopleChooserState();
}

class _PeopleChooserState extends State<PeopleChooser> {
  final _ids = <int>{};
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H2(widget.title),
        Loader<Page<User>>(
          load: () => context.repos.people.connections('connected'),
          builder: (context, p, _) {
            final l = p.items.where((u) => !widget.skip.contains(u.id)).toList();
            return l.isEmpty ? Padding(padding: const EdgeInsets.all(24), child: Muted('Everyone you know is already here.'.tr, align: TextAlign.center)) : Column(children: [for (final u in l) CheckPerson(u, _ids.contains(u.id), () => setState(() => _ids.contains(u.id) ? _ids.remove(u.id) : _ids.add(u.id)))]);
          },
        ),
        gap8,
        AsyncButton(widget.button, _ids.isEmpty ? null : () async {
          final nav = Navigator.of(context);
          await widget.onDone(_ids.toList());
          nav.pop();
        }),
      ]);
}

class CheckPerson extends StatelessWidget {
  const CheckPerson(this.user, this.on, this.onTap, {super.key});
  final User user;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(checked: on, child: PersonRow(user, onTap: onTap, trailing: SizedBox(width: 44, height: 44, child: Icon(on ? LucideIcons.circleCheckBig : LucideIcons.circle, size: 26, color: on ? C.blue : C.border))));
}

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});
  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _form = GlobalKey<FormState>(), _name = TextEditingController(), _about = TextEditingController();
  String _privacy = 'private';
  bool _chat = true;
  XFile? _cover;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    final r = context.repos, bus = context.bus;
    final cover = _cover == null ? null : (await r.media.send(_cover!, 'image')).id;
    final g = await r.groups.create(name: _name.text.trim(), about: _about.text.trim(), privacy: _privacy, chat: _chat, coverId: cover);
    bus..bump('groups')..bump('chats');
    if (mounted) context.pushReplacement('/group/${g.id}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Create group'.tr),
        body: Form(
          key: _form,
          child: FormPage(children: [
            InkWell(
              onTap: () async {
                final f = await pickPhoto(context);
                if (f != null && mounted) setState(() => _cover = f);
              },
              child: _cover != null
                  ? ClipRRect(borderRadius: BorderRadius.circular(8), child: AppImage(localUrl(_cover!), height: 130, width: double.infinity))
                  : CustomPaint(painter: DashedBorder(), child: SizedBox(height: 96, child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 10, children: [Icon(LucideIcons.imagePlus, size: 26, color: C.blue), Text('Add cover photo'.tr, style: TextStyle(fontWeight: FontWeight.w600, color: C.blue))]))),
            ),
            Field('Group name'.tr, _name, hint: 'For example: 5th semester project'.tr, validate: required_, maxLength: 80),
            Field('What is it for?'.tr, _about, hint: 'Class notes, project work, reunion plans'.tr, lines: 2, maxLength: 300),
            FieldLabel('Who can join?'.tr),
            for (final (k, i, t, d) in [('public', LucideIcons.globe, 'Public', 'Anyone verified can see posts and join'), ('private', LucideIcons.lock, 'Private', 'People ask to join, members see posts'), ('hidden', LucideIcons.eyeOff, 'Hidden', 'Only invited people can find it')])
              ChoiceTile(i, t.tr, d.tr, _privacy == k, () => setState(() => _privacy = k)),
            SwitchLine('Make a group chat too'.tr, _chat, (v) => setState(() => _chat = v), sub: 'New members are added to the chat'.tr, bold: true),
          ]),
        ),
        bottomNavigationBar: Footer(children: [AsyncButton('Create group'.tr, _create)]),
      );
}

class GroupManageScreen extends StatelessWidget {
  const GroupManageScreen(this.id, {super.key});
  final int id;

  @override
  Widget build(BuildContext context) => Loader<Group>(
        load: () => context.repos.groups.one(id),
        topics: ['group$id'],
        waiting: Scaffold(appBar: TopBar('Manage group'.tr), body: const Busy()),
        builder: (context, g, _) {
          final bus = context.bus, repo = context.repos.groups;
          Future<void> rule(String k, bool v) => context.attempt(() async { await repo.update(id, {k: v}); bus.bump('group$id'); });
          return Scaffold(
            backgroundColor: C.grey,
            appBar: TopBar((g.manages ? 'Manage group' : 'Group settings').tr, sub: g.name),
            body: ListView(children: [
              if (g.manages) ...[
                Loader<List<User>>(
                  load: () => repo.requests(id),
                  topics: ['group$id'],
                  builder: (context, l, _) => l.isEmpty
                      ? const SizedBox()
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Section(title: l.length == 1 ? '1 person asked to join'.tr : '{0} people asked to join'.trf([l.length]), children: [
                            for (final u in l)
                              PersonRow(u, key: ValueKey(u.id), tag: false, trailing: Row(children: [
                                AsyncButton('Approve'.tr, () async { await repo.answerRequest(id, u.id, true); bus..bump('group$id')..bump('groups'); }, small: true),
                                IconBtn(LucideIcons.x, 'Refuse', () => context.attempt(() async { await repo.answerRequest(id, u.id, false); bus.bump('group$id'); }), color: C.muted),
                              ])),
                          ]),
                        ),
                ),
                Loader<List<Post>>(
                  load: () => repo.waiting(id),
                  topics: ['group$id'],
                  builder: (context, l, _) {
                    Future<void> answer(Post p, bool yes) async {
                      await repo.answerPost(id, p.id, yes);
                      bus..bump('group$id')..bump('posts');
                    }
                    if (l.isEmpty) return const SizedBox();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Section(title: l.length == 1 ? '1 post waits for you'.tr : '{0} posts wait for you'.trf([l.length]), children: [
                        for (final p in l)
                          Column(key: ValueKey(p.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            SharedPost(p),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Row(spacing: 10, children: [AsyncButton('Approve'.tr, () => answer(p, true), small: true), AsyncButton('Refuse'.tr, () => answer(p, false), small: true, kind: Btn.plain)]),
                            ),
                          ]),
                      ]),
                    );
                  },
                ),
                Section(title: 'Group page'.tr, children: [
                  gap8,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 120,
                      child: Stack(fit: StackFit.expand, children: [
                        g.cover == null ? Container(decoration: const BoxDecoration(gradient: C.night)) : AppImage(g.cover, label: 'Cover photo'.tr),
                        Positioned(right: 8, bottom: 8, child: CoverButton(hasCover: g.cover != null, onSave: (x) => saveGroup(context, id, {'cover_id': x}))),
                      ]),
                    ),
                  ),
                  gap8,
                  MenuLine(LucideIcons.pencil, 'Edit name and description'.tr, () => editPlace(context, name: g.name, about: g.about, save: (d) => saveGroup(context, id, d)), sub: g.name),
                ]),
                gap8,
                Section(title: 'Rules'.tr, children: [
                  gap8,
                  SwitchLine('Admins approve each post'.tr, g.approvePosts, (v) => rule('approve_posts', v), sub: 'Posts wait until you check them'.tr, bold: true),
                  gap8,
                  SwitchLine('Only teachers can post'.tr, g.teachersOnly, (v) => rule('teachers_only', v), sub: 'Others can still comment'.tr, bold: true),
                ]),
                gap8,
              ],
              Loader<List<GroupMember>>(
                load: () => repo.members(id),
                topics: ['group$id'],
                builder: (context, l, _) => Section(title: 'Group team'.tr, trailing: LinkText('Add'.tr, () => inviteToGroup(context, g)), children: [for (final m in l) if (m.role != 'member') GroupPerson(g, m, key: ValueKey(m.user.id), sub: roleText(m)), if (g.membership == 'admin') Padding(padding: const EdgeInsets.only(top: 6), child: Muted('To give someone a role, open Members on the group page and tap the three dots.'.tr))]),
              ),
              gap8,
              Section(children: [
                MenuLine(LucideIcons.link, 'Invite link'.tr, () { Clipboard.setData(ClipboardData(text: g.inviteUrl)); context.toast('Link copied'.tr); }, sub: 'Copy and send to your batch'.tr),
                MenuLine(LucideIcons.logOut, 'Leave group'.tr, () async {
                  if (!await confirm(context, title: 'Leave {0}?'.trf([g.name]), body: 'You can ask to join again later.'.tr, yes: 'Leave group'.tr) || !context.mounted) return;
                  if (await context.attempt(() => repo.leave(id)) && context.mounted) { bus.bump('groups'); context.go('/groups'); }
                }, color: C.red),
              ]),
              const SizedBox(height: 16),
            ]),
          );
        },
      );
}
