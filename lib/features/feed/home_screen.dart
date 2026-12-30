import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/post_store.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../shell.dart';
import 'create_post.dart';
import 'post_feed.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  late final DataBus _bus = context.bus;
  late int _seen;

  @override
  void initState() {
    super.initState();
    _seen = _bus.version('home top');
    _bus.addListener(_top);
  }

  /// Home was tapped while it was open: go to the top, or look for new posts when already there.
  void _top() {
    if (_bus.version('home top') == _seen) return;
    _seen = _bus.version('home top');
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    } else {
      _bus..bump('posts')..bump('stories');
    }
  }

  @override
  void dispose() {
    _bus.removeListener(_top);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: const HomeHeader(),
        body: PostFeed(
          '/feed',
          controller: _scroll,
          ads: true,
          header: const [ComposeBox(), gap8, StoryStrip(), gap8],
          empty: 'Your feed is empty. Connect with people to see their posts.',
          onRefresh: () async {
            context.bus.bump('stories');
            await context.session.refreshCounts();
          },
        ),
      );
}

/// "Write something" box, also used on group pages.
class ComposeBox extends StatelessWidget {
  const ComposeBox({super.key, this.args = const CreateArgs()});
  final CreateArgs args;
  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, String l, Color c, VoidCallback go) => Expanded(child: InkWell(onTap: go, child: Container(constraints: const BoxConstraints(minHeight: 46), child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 7, children: [Icon(i, size: 21, color: c), Text(l.tr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.muted))]))));
    return Material(
      color: C.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Column(spacing: 4, children: [
          Row(spacing: 10, children: [
            Avatar(context.watch<Session>().me, size: 44),
            Expanded(
              child: Material(
                shape: StadiumBorder(side: BorderSide(color: C.border, width: 1.5)),
                color: C.card,
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: () => context.push('/create', extra: args), child: Container(constraints: const BoxConstraints(minHeight: 44), alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(args.placeName == null ? 'Write something for your campus'.tr : 'Write something in {0}'.trf([args.placeName]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.muted, fontWeight: FontWeight.w500)))),
              ),
            ),
          ]),
          Row(children: [
            b(LucideIcons.image, 'Photo', C.blue, () => context.push('/create', extra: args.starting('photo'))),
            b(LucideIcons.video, 'Video', C.teal, () => context.push('/video-upload', extra: args)),
            b(LucideIcons.chartNoAxesColumn, 'Poll', C.brown, () => context.push('/create', extra: args.starting('poll'))),
          ]),
        ]),
      ),
    );
  }
}

class StoryStrip extends StatelessWidget {
  const StoryStrip({super.key});

  Widget _item(String name, Widget face, VoidCallback go) => SizedBox(width: 78, child: Semantics(button: true, child: InkWell(onTap: go, child: Column(spacing: 5, children: [SizedBox(height: 66, child: Center(child: face)), Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.3))]))));

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me;
    return Container(
      color: C.card,
      height: 112,
      child: Loader<List<StoryGroup>>(
        load: () => context.repos.stories.list(),
        topics: const ['stories'],
        waiting: const SizedBox(),
        builder: (context, groups, _) {
          final mine = groups.where((g) => g.user.id == me?.id).firstOrNull;
          return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(8, 11, 8, 0), children: [
            _item(
              'Your story'.tr,
              Stack(clipBehavior: Clip.none, children: [
                Avatar(me, size: 64, ring: mine == null ? null : C.blue, ringWidth: 3),
                Positioned(right: -3, bottom: -3, child: InkWell(onTap: () => context.push('/story/new'), child: Container(width: 24, height: 24, decoration: BoxDecoration(shape: BoxShape.circle, color: C.blueFill, border: Border.all(color: C.card, width: 2.5)), child: const Icon(LucideIcons.plus, size: 14, color: Colors.white)))),
              ]),
              () => context.push(mine == null ? '/story/new' : '/story/${me!.id}'),
            ),
            for (final g in groups)
              if (g != mine)
                _item(
                  g.user.firstName,
                  Container(width: 66, height: 66, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: g.allSeen ? C.pick(0xFFB9BDC4, 0xFF4A525E) : roleColor(g.user.role))), child: Avatar(g.user, size: 54)),
                  () => context.push('/story/${g.user.id}'),
                ),
          ]);
        },
      ),
    );
  }
}
