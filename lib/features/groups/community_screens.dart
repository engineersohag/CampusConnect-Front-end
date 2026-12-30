import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../feed/create_post.dart';
import '../feed/post_feed.dart';
import '../shell.dart';
import 'group_screens.dart';
import 'place_tools.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});
  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  String _tab = 'joined';
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Communities'.tr, actions: [IconBtn(LucideIcons.plus, 'Create community', () => context.push('/community/new'), color: C.blue)]),
        bottomNavigationBar: const SutroNav(2),
        body: Column(children: [
          TabsRow(const {'joined': 'Joined', 'find': 'Find more'}, _tab, (v) => setState(() => _tab = v)),
          Expanded(
            child: Loader<List<Community>>(
              key: ValueKey(_tab),
              load: () => context.repos.communities.list(_tab),
              topics: const ['communities'],
              builder: (context, l, reload) => RefreshIndicator(
                onRefresh: reload,
                child: ListView(children: [
                  if (l.isEmpty) EmptyState(LucideIcons.building2, 'Nothing here yet'.tr),
                  if (_tab == 'joined')
                    for (final c in l)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: C.card,
                          child: InkWell(
                            onTap: () => context.push('/community/${c.id}'),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              c.cover == null ? Container(height: 90, decoration: const BoxDecoration(gradient: C.night)) : AppImage(c.cover, height: 130),
                              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: Row(spacing: 10, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(c.name, size: 18), Muted(c.pending ? 'Waiting for an admin to approve'.tr : [membersText(c.members), if (c.official) 'official community'.tr].join(', '))])), if (c.official) const VerifiedTick(size: 22)])),
                            ]),
                          ),
                        ),
                      )
                  else if (l.isNotEmpty)
                    Section(title: 'Popular now'.tr, children: [for (final c in l) PlaceRow(key: ValueKey(c.id), cover: c.cover, title: c.name, sub: membersText(c.members), onTap: () => context.push('/community/${c.id}'), trailing: _CommunityJoin(c))]),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _CommunityJoin extends StatelessWidget {
  const _CommunityJoin(this.c, {this.wide = false});
  final Community c;
  final bool wide;
  @override
  Widget build(BuildContext context) => AsyncButton((c.joined ? 'Joined' : wide ? 'Join community' : 'Join').tr, () async {
        final bus = context.bus;
        await context.repos.communities.join(c.id, !c.joined);
        bus..bump('communities')..bump('community${c.id}');
      }, small: true, wide: wide, kind: c.joined ? Btn.plain : wide ? Btn.primary : Btn.outline);
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen(this.id, {super.key});
  final int id;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  String _cat = 'all';

  Future<void> _save(int id, Json change) async {
    final bus = context.bus;
    await context.repos.communities.update(id, change);
    bus..bump('community$id')..bump('communities');
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: pageBars,
        child: Scaffold(
          backgroundColor: C.grey,
          body: StatusShade(cover: 150, child: Loader<Community>(
            load: () => context.repos.communities.one(widget.id),
            topics: ['community${widget.id}'],
            waiting: const Center(child: Busy()),
            builder: (context, c, reload) {
              return PostFeed(
                '/communities/${c.id}/posts',
                query: _cat == 'all' ? null : {'category': _cat},
                onRefresh: reload,
                empty: c.pending ? 'Posting opens after an admin approves this community' : 'No posts here yet',
                header: [
                  PlaceCover(
                    cover: c.cover,
                    height: 150,
                    manages: c.manages,
                    onSave: (x) => _save(c.id, {'cover_id': x}),
                    trailing: c.manages ? IconBtn(LucideIcons.pencil, 'Edit description', () => editPlace(context, about: c.about, aboutNeeded: true, save: (d) => _save(c.id, d)), color: Colors.white, bg: C.scrim) : null,
                  ),
                  Section(children: [
                    Row(spacing: 8, children: [Flexible(child: H1(c.name, size: 22)), if (c.official) const VerifiedTick(size: 20)]),
                    Muted(c.pending ? 'Waiting for an admin to approve'.tr : c.members == 1 ? '1 member'.tr : '{0} members: students, teachers and alumni'.trf([c.members]), size: 15),
                    if (c.about.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c.about)),
                    if (!c.pending)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(spacing: 8, children: [Expanded(child: _CommunityJoin(c, wide: true)), if (c.canPost) Expanded(child: SButton.small('Create post'.tr, () => context.push('/create', extra: CreateArgs(communityId: c.id, placeName: c.name, canNotice: c.canNotice)), wide: true))]),
                      ),
                  ]),
                  Container(color: C.card, padding: const EdgeInsets.only(bottom: 12), child: ChipsRow(const {'all': 'All', 'notice': 'Notices', 'help': 'Study help', 'job': 'Jobs', 'event': 'Events'}, _cat, (v) => setState(() => _cat = v), pad: 16)),
                  gap8,
                ],
              );
            },
          )),
        ),
      );
}

class CreateCommunityScreen extends StatefulWidget {
  const CreateCommunityScreen({super.key});
  @override
  State<CreateCommunityScreen> createState() => _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends State<CreateCommunityScreen> {
  final _form = GlobalKey<FormState>(), _name = TextEditingController(), _about = TextEditingController();
  String _topic = 'technology';

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Create community'.tr),
        body: Form(
          key: _form,
          child: FormPage(children: [
            Note(LucideIcons.info, 'Communities are open to many people, so an admin approves each new one. For your own batch or team, make a group.'.tr, bg: C.tint, fg: C.navyInk),
            Field('Community name'.tr, _name, hint: 'For example: Robotics Bangladesh'.tr, validate: required_, maxLength: 80),
            Field('Description'.tr, _about, hint: 'Who is it for and what is shared here?'.tr, lines: 3, validate: required_, maxLength: 400),
            FieldLabel('What is it about?'.tr),
            for (final (k, i, t, d) in [('institute', LucideIcons.school, 'An institute', 'One campus, all technologies'), ('technology', LucideIcons.cpu, 'A technology or topic', 'People from any institute'), ('city', LucideIcons.mapPin, 'A city', 'Alumni and students living nearby')])
              ChoiceTile(i, t.tr, d.tr, _topic == k, () => setState(() => _topic = k)),
          ]),
        ),
        bottomNavigationBar: Footer(children: [
          AsyncButton('Send for approval'.tr, () async {
            if (!_form.currentState!.validate()) return;
            final bus = context.bus;
            await context.repos.communities.create(name: _name.text.trim(), about: _about.text.trim(), topic: _topic);
            bus.bump('communities');
            if (!context.mounted) return;
            context.toast('Sent. An admin will look at it soon.'.tr);
            context.back();
          }),
        ]),
      );
}
