import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:provider/provider.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/post_store.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import 'create_post.dart';
import 'edit_post.dart';
import 'event_parts.dart';
import 'people_sheet.dart';

typedef Reaction = ({String key, IconData icon, Color color, String label});
const reactions = <Reaction>[
  (key: 'like', icon: LucideIcons.thumbsUp, color: C.blueFill, label: 'Like'),
  (key: 'love', icon: LucideIcons.heart, color: C.redFill, label: 'Love'),
  (key: 'helpful', icon: LucideIcons.lightbulb, color: C.brownFill, label: 'Helpful'),
  (key: 'congrats', icon: LucideIcons.partyPopper, color: C.tealFill, label: 'Congrats'),
];
Reaction? reactionOf(String? k) => reactions.where((r) => r.key == k).firstOrNull;

void reactTo(BuildContext context, Post p, String? type) => context.attempt(() => context.posts.react(p.id, type));

/// One post in a list. Always reads the newest copy from [PostStore].
class PostCard extends StatelessWidget {
  const PostCard(this.id, {super.key, this.full = false, this.inPlace = false});
  final int id;

  /// True on the page of a group or community, where its name is already on top.
  final bool inPlace;

  /// True on the post page: no action row, the text is not a link.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final post = context.select<PostStore, Post?>((s) => s.gone(id) ? null : s[id]);
    if (post == null) return const SizedBox();
    if (post.kind == 'notice') return _Notice(post, inPlace, !full);
    if (post.kind == 'event') return _Event(post, inPlace, !full);
    return Material(
      color: C.card,
      child: InkWell(
        onTap: full ? null : () => context.push('/post/$id'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PostHead(post, menu: !full, inPlace: inPlace),
          if (post.poll == null && post.text.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: full ? LinkedText(post.text, style: const TextStyle(height: 1.5), select: true) : _Text(post.text)),
          if (post.poll != null) PollView(post),
          if (post.shared != null) SharedPost(post.shared!),
          if (post.media.isNotEmpty && post.poll == null && post.text.isEmpty) const SizedBox(height: 10),
          if (post.media.isNotEmpty) PostMedia(post),
          if (!full) ActionRow(post),
        ]),
      ),
    );
  }
}

/// A post of a group or community leads with the name of that place, with the writer under it.
/// A post of a person leads with the person.
class PostHead extends StatelessWidget {
  const PostHead(this.post, {super.key, this.menu = true, this.inPlace = false});
  final Post post;
  final bool menu, inPlace;
  @override
  Widget build(BuildContext context) {
    final place = !inPlace && post.placeId != null && post.placeName != null, community = post.placeType == 'community';
    void author() => openProfile(context, post.author.id);
    void open() => context.push('/${post.placeType}/${post.placeId}');
    final when = [if (post.waiting) 'Waiting for a group admin'.tr, if (post.pinned) 'Pinned post'.tr, ago(post.at), if (post.edited) 'Edited'.tr, if (place) (community ? 'Community post' : 'Group post').tr].join(', ');
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, menu ? 8 : 16, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (place)
          SizedBox.square(
            dimension: 54,
            child: Stack(children: [
              InkWell(onTap: open, child: Container(width: 46, height: 46, decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(10)), child: Icon(community ? LucideIcons.school : LucideIcons.users, size: 24, color: C.blue))),
              Positioned(right: 0, bottom: 0, child: InkWell(customBorder: const CircleBorder(), onTap: author, child: Avatar(post.author, size: 30, ring: C.card, ringWidth: 2))),
            ]),
          )
        else
          InkWell(customBorder: const CircleBorder(), onTap: author, child: Avatar(post.author, size: 50)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (place) InkWell(onTap: open, child: Bold(post.placeName!, size: 17, lines: 2)),
            InkWell(onTap: author, child: NameRow(post.author, size: place ? 15 : 16)),
            if (!place) Muted(post.author.subtitle, lines: 1),
            Muted(when, size: 13, lines: 1),
          ]),
        ),
        if (menu) IconBtn(LucideIcons.ellipsis, 'More options', () => showPostOptions(context, post), color: C.muted),
      ]),
    );
  }
}

/// Long posts open with "See more".
class _Text extends StatefulWidget {
  const _Text(this.text);
  final String text;
  @override
  State<_Text> createState() => _TextState();
}

class _TextState extends State<_Text> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > 320 || '\n'.allMatches(widget.text).length > 6;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LinkedText(widget.text, maxLines: long && !_open ? 6 : null, style: const TextStyle(height: 1.5)),
      if (long && !_open) LinkText('See more'.tr, () => setState(() => _open = true)),
    ]);
  }
}

class PlayDisc extends StatelessWidget {
  const PlayDisc({super.key, this.size = 64});
  final double size;
  @override
  Widget build(BuildContext context) => Container(width: size, height: size, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.scrim), child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: size * .62));
}

class VideoThumb extends StatelessWidget {
  const VideoThumb({super.key, required this.thumb, required this.seconds, required this.onTap, this.height = 220, this.disc = 64});
  final String? thumb;
  final int seconds;
  final VoidCallback onTap;
  final double height, disc;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Play video'.tr,
        child: InkWell(
          onTap: onTap,
          child: Stack(alignment: Alignment.center, children: [
            thumb == null ? Container(height: height, color: C.navy) : AppImage(thumb, height: height, width: double.infinity),
            PlayDisc(size: disc),
            if (seconds > 0) Positioned(right: 10, bottom: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: C.scrim, borderRadius: BorderRadius.circular(4)), child: Text(duration(seconds), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, height: 1.2)))),
          ]),
        ),
      );
}

class PostMedia extends StatelessWidget {
  const PostMedia(this.post, {super.key});
  final Post post;
  @override
  Widget build(BuildContext context) {
    final m = post.media;
    if (m.first.isVideo) return VideoThumb(thumb: m.first.thumb, seconds: m.first.seconds, onTap: () => context.push('/video/${m.first.id}'));
    final photos = m.where((x) => !x.isVideo).toList();
    Widget one(int i, {double? h}) => InkWell(onTap: () => openPhotos(context, [for (final p in photos) p.url], i), child: AppImage(photos[i].url, height: h, width: double.infinity, label: 'Photo'.tr));
    if (photos.length == 1) return ConstrainedBox(constraints: const BoxConstraints(maxHeight: 420), child: photos.first.url.startsWith('asset:') ? one(0, h: 210) : one(0));
    final more = photos.length - 4;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 3,
      crossAxisSpacing: 3,
      childAspectRatio: 1.2,
      children: [
        for (var i = 0; i < photos.length && i < 4; i++)
          Stack(fit: StackFit.expand, children: [one(i), if (i == 3 && more > 0) IgnorePointer(child: Container(color: const Color(0x99081424), alignment: Alignment.center, child: Text('+${num_(more)}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700))))]),
      ],
    );
  }
}

void openPhotos(BuildContext context, List<String> urls, int start) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (c) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightBars,
        child: Scaffold(
          backgroundColor: const Color(0xFF0A1420),
          body: SafeArea(
            child: Stack(children: [
              PageView(controller: PageController(initialPage: start), children: [for (final u in urls) InteractiveViewer(maxScale: 5, child: Center(child: AppImage(u, fit: BoxFit.contain)))]),
              Positioned(left: 8, top: 8, child: IconBtn(LucideIcons.x, 'Close', () => Navigator.pop(c), color: Colors.white, bg: C.scrim)),
            ]),
          ),
        ),
      ),
    ));

class PollView extends StatelessWidget {
  const PollView(this.post, {super.key});
  final Post post;
  @override
  Widget build(BuildContext context) {
    final p = post.poll!, ended = p.endsAt != null && p.endsAt!.isBefore(DateTime.now()), show = p.myVote != null || ended;
    final left = p.endsAt?.difference(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        if (post.text.isNotEmpty && post.text != p.question) Text(post.text),
        Bold(p.question),
        for (final o in p.options)
          if (show)
            Semantics(
              label: '${o.text}, ${p.total == 0 ? 0 : (o.votes * 100 / p.total).round()}%',
              excludeSemantics: true,
              child: InkWell(
                onTap: ended || o.id == p.myVote ? null : () => context.attempt(() => context.posts.vote(post.id, o.id)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(children: [
                    Positioned.fill(child: Container(color: C.grey, alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: p.total == 0 ? 0 : o.votes / p.total, child: Container(color: C.pick(0xFFC5DCF3, 0xFF24507E))))),
                    Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(spacing: 8, children: [
                        Expanded(child: Text(o.text, style: const TextStyle(fontWeight: FontWeight.w600))),
                        if (o.id == p.myVote) Icon(LucideIcons.circleCheck, size: 20, color: C.blue),
                        Text('${num_(p.total == 0 ? 0 : o.votes * 100 / p.total)}%', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ]),
                ),
              ),
            )
          else
            Material(
              color: C.card,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: C.blue, width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: () => context.attempt(() => context.posts.vote(post.id, o.id)), child: Container(constraints: const BoxConstraints(minHeight: 46), alignment: Alignment.center, padding: const EdgeInsets.all(8), child: Text(o.text, style: TextStyle(color: C.blue, fontWeight: FontWeight.w600)))),
            ),
        Muted('${'{0} votes'.trf([p.total])}, ${ended ? 'ended'.tr : left == null ? '' : left.inHours < 24 ? 'ends today'.tr : left.inDays == 1 ? 'ends tomorrow'.tr : 'ends in {0} days'.trf([left.inDays])}'),
      ]),
    );
  }
}

class SharedPost extends StatelessWidget {
  const SharedPost(this.post, {super.key});
  final Post post;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
        child: InkWell(
          onTap: () => context.push('/post/${post.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PostHead(post, menu: false),
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: Text(post.text, maxLines: 4, overflow: TextOverflow.ellipsis)),
            if (post.media.isNotEmpty) AppImage(post.media.first.isVideo ? post.media.first.thumb : post.media.first.url, height: 150),
          ]),
        ),
      );
}

class ActionRow extends StatelessWidget {
  const ActionRow(this.post, {super.key});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final mine = reactionOf(post.myReaction), others = post.reactions - (mine == null ? 0 : 1);
    // The list does not say which kinds others used, so theirs show as a like.
    final faces = {?mine, if (others > 0) reactions.first};
    Widget btn(IconData i, String l, VoidCallback tap, {Color? c, VoidCallback? hold}) => Expanded(
          child: Semantics(
            button: true,
            child: InkWell(onTap: tap, onLongPress: hold, child: Container(constraints: const BoxConstraints(minHeight: 46), child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 7, children: [Icon(i, size: 20, color: c ?? C.muted), Flexible(child: Text(l.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c ?? C.muted)))]))),
          ),
        );
    return Column(children: [
      if (post.reactions + post.comments > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(children: [
            if (post.reactions > 0) ...[
              SizedBox(width: faces.length * 14 + 6, height: 20, child: Stack(children: [for (final (i, r) in faces.indexed) Positioned(left: i * 14, child: Container(width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, color: r.color, border: Border.all(color: C.card, width: 1.5)), child: Icon(r.icon, size: 11, color: Colors.white)))])),
              const SizedBox(width: 6),
              Expanded(child: Semantics(button: true, child: InkWell(onTap: () => showReactions(context, post.id), child: Muted(mine == null ? num_(others) : others == 0 ? 'You'.tr : others == 1 ? 'You and 1 other'.tr : 'You and {0} others'.trf([others]), lines: 1)))),
            ] else
              const Spacer(),
            if (post.comments > 0) Muted(post.comments == 1 ? '1 comment'.tr : '{0} comments'.trf([post.comments])),
          ]),
        ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: C.line))),
        child: Row(children: [
          btn(mine?.icon ?? LucideIcons.thumbsUp, mine == null ? 'Like' : mine.key == 'like' ? 'Liked' : mine.label, () => reactTo(context, post, mine == null ? 'like' : null), c: mine == null ? C.muted : C.text(mine.color), hold: () => _choose(context)),
          btn(LucideIcons.messageCircle, 'Comment', () => context.push('/post/${post.id}')),
          btn(LucideIcons.share2, 'Share', () => showShareSheet(context, post)),
        ]),
      ),
    ]);
  }

  void _choose(BuildContext context) {
    HapticFeedback.selectionClick();
    showSheet<void>(context, (c) => ReactionPicker(selected: post.myReaction, onPick: (k) { Navigator.pop(c); reactTo(context, post, k); }));
  }
}

class ReactionPicker extends StatelessWidget {
  const ReactionPicker({super.key, required this.selected, required this.onPick, this.trailing});
  final String? selected;
  final ValueChanged<String?> onPick;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(spacing: 6, children: [
        for (final r in reactions)
          Expanded(
            child: Semantics(
              button: true,
              selected: r.key == selected,
              child: Material(
                color: r.key == selected ? C.tint : C.card,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onPick(r.key == selected ? null : r.key),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Column(spacing: 6, children: [Container(width: 32, height: 32, decoration: BoxDecoration(shape: BoxShape.circle, color: r.color), child: Icon(r.icon, size: 18, color: Colors.white)), Text(r.label.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w600, color: r.key == selected ? C.navyInk : C.muted))])),
                ),
              ),
            ),
          ),
        if (trailing != null) Expanded(child: trailing!),
      ]);
}

class _Notice extends StatelessWidget {
  const _Notice(this.post, this.inPlace, this.menu);
  final Post post;
  final bool inPlace, menu;
  @override
  Widget build(BuildContext context) => Material(
        color: C.pick(0xFFFFF6E3, 0xFF2A2212),
        child: InkWell(
          onTap: menu ? () => context.push('/post/${post.id}') : null,
          child: Padding(padding: EdgeInsets.fromLTRB(16, 14, menu ? 8 : 16, 14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(LucideIcons.megaphone, size: 25, color: C.brown), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (!inPlace && post.placeName != null) Bold(post.placeName!, size: 15), Bold(post.title, size: 17), Text(post.text, style: const TextStyle(fontSize: 15)), Muted([if (post.pinned) 'Pinned post'.tr, post.author.name, ago(post.at)].join(', ')), if (post.media.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: PostMedia(post))])), if (menu) IconBtn(LucideIcons.ellipsis, 'More options', () => showPostOptions(context, post), color: C.muted)])),
        ),
      );
}

class _Event extends StatelessWidget {
  const _Event(this.post, this.inPlace, this.menu);
  final Post post;
  final bool inPlace, menu;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        child: InkWell(
          onTap: menu ? () => context.push('/post/${post.id}') : null,
          child: Padding(padding: EdgeInsets.fromLTRB(16, 14, menu ? 8 : 16, 14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [DateTile(post.event?.at), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (!inPlace && post.placeName != null) Bold(post.placeName!, size: 15), Bold(post.title, size: 18), Muted(post.text, size: 15), Muted([if (post.waiting) 'Waiting for a group admin'.tr, if (post.pinned) 'Pinned post'.tr, post.author.name].join(', ')), EventBox(post), if (post.media.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: PostMedia(post))])), if (menu) IconBtn(LucideIcons.ellipsis, 'More options', () => showPostOptions(context, post), color: C.muted)])),
        ),
      );
}

// ---- sheets
void showShareSheet(BuildContext context, Post post) => showSheet<void>(context, (_) => _ShareSheet(context, post));

class _ShareSheet extends StatefulWidget {
  const _ShareSheet(this.page, this.post);
  final BuildContext page;
  final Post post;
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _sent = <int>{};
  int get _target => widget.post.shared?.id ?? widget.post.id;

  void _go(VoidCallback f) {
    Navigator.pop(context);
    f();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H2('Share this post'.tr),
        const SizedBox(height: 12),
        SizedBox(
          height: 138,
          child: Loader<Page<User>>(
            load: () => context.repos.people.connections('connected'),
            waiting: const Center(child: CircularProgressIndicator()),
            builder: (context, page, _) => page.items.isEmpty
                ? Center(child: Muted('Connect with people to send posts to them.'.tr, align: TextAlign.center))
                : ListView(scrollDirection: Axis.horizontal, children: [
                    for (final u in page.items)
                      SizedBox(
                        width: 92,
                        child: Column(spacing: 6, children: [
                          Avatar(u, size: 56),
                          Text(u.firstName, maxLines: 1, style: const TextStyle(fontSize: 14, height: 1.2)),
                          _sent.contains(u.id)
                              ? SButton.small('Sent'.tr, null)
                              : SButton.small('Send'.tr, () async {
                                  setState(() => _sent.add(u.id));
                                  if (!await context.attempt(() => context.repos.posts.sendTo(_target, u.id)) && mounted) setState(() => _sent.remove(u.id));
                                }),
                        ]),
                      ),
                  ]),
          ),
        ),
        const Divider(height: 14),
        MenuLine(LucideIcons.repeat2, 'Share to my feed'.tr, () => _go(() => widget.page.push('/create', extra: CreateArgs(share: widget.post.shared ?? widget.post))), sub: 'Add your own words first'.tr),
        MenuLine(LucideIcons.messagesSquare, 'Share in a group'.tr, () => _go(() => _pickGroup(widget.page)), sub: 'Choose one of your groups'.tr),
        MenuLine(LucideIcons.link, 'Copy link'.tr, () {
          Clipboard.setData(ClipboardData(text: '${AppConfig.shareBaseUrl}/post/$_target'));
          _go(() => widget.page.toast('Link copied'.tr));
        }, sub: 'Only members can open it'.tr),
      ]);

  void _pickGroup(BuildContext page) => showSheet<void>(
        page,
        (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          H2('Share in a group'.tr),
          Loader<List<Group>>(
            load: () => c.repos.groups.list('mine'),
            builder: (c, groups, _) => groups.isEmpty
                ? Padding(padding: const EdgeInsets.all(24), child: Muted('You are not in a group yet.'.tr, align: TextAlign.center))
                : Column(children: [
                    for (final g in groups)
                      MenuLine(LucideIcons.messagesSquare, g.name, () {
                        Navigator.pop(c);
                        page.push('/create', extra: CreateArgs(share: widget.post.shared ?? widget.post, groupId: g.id, placeName: g.name));
                      }),
                  ]),
          ),
        ]),
      );
}

const reportReasons = {'spam': 'Spam or a fake offer', 'abuse': 'Bullying or abuse', 'fake': 'Fake account', 'unsuitable': 'Not suitable for campus'};

void showPostOptions(BuildContext context, Post post, {VoidCallback? onGone}) {
  final mine = post.author.id == context.session.me?.id;
  showSheet<void>(
    context,
    (c) => Column(children: [
      MenuLine(post.saved ? LucideIcons.bookmarkMinus : LucideIcons.bookmark, (post.saved ? 'Remove from saved' : 'Save post').tr, () {
        Navigator.pop(c);
        context.attempt(() async {
          await context.posts.save(post.id, !post.saved);
          if (context.mounted) context.toast((post.saved ? 'Removed from saved' : 'Post saved').tr);
        });
      }, sub: post.saved ? null : 'Find it later in your menu'.tr, arrow: false),
      if (mine)
        MenuLine(LucideIcons.pencil, 'Edit post'.tr, () {
          Navigator.pop(c);
          openEditPost(context, post);
        }, sub: 'Change the words'.tr, arrow: false),
      if (post.canManage)
        MenuLine(post.pinned ? LucideIcons.pinOff : LucideIcons.pin, (post.pinned ? 'Unpin post' : 'Pin post').tr, () async {
          Navigator.pop(c);
          final bus = context.bus;
          if (await context.attempt(() => context.posts.pin(post.id, !post.pinned))) {
            bus.bump('posts');
            if (context.mounted) context.toast((post.pinned ? 'The post is not on top now' : 'The post stays on top').tr);
          }
        }, sub: post.pinned ? null : 'Keep it on top of {0}'.trf([post.placeName ?? '']), arrow: false),
      if (post.text.isNotEmpty)
        MenuLine(LucideIcons.copy, 'Copy text'.tr, () {
          Navigator.pop(c);
          Clipboard.setData(ClipboardData(text: post.text));
          context.toast('Text copied'.tr);
        }, arrow: false),
      if (mine || post.canManage)
        MenuLine(LucideIcons.trash2, 'Delete post'.tr, () async {
          Navigator.pop(c);
          if (!await confirm(context, title: 'Delete this post?'.tr, body: 'It also removes the comments. You cannot undo this.'.tr, yes: 'Delete post'.tr) || !context.mounted) return;
          if (await context.attempt(() => context.posts.delete(post.id))) onGone?.call();
        }, sub: mine ? null : 'You run this place'.tr, color: C.red, arrow: false),
      if (!mine) ...[
        MenuLine(LucideIcons.eyeOff, 'Hide post'.tr, () async {
          Navigator.pop(c);
          if (await context.attempt(() => context.posts.hide(post.id)) && context.mounted) {
            context.toast('Post hidden'.tr);
            onGone?.call();
          }
        }, sub: 'See fewer posts like this'.tr, arrow: false),
        MenuLine(LucideIcons.bellOff, 'Mute {0}'.trf([post.author.name]), () async {
          Navigator.pop(c);
          final people = context.repos.people;
          if (await context.attempt(() => context.posts.removeAuthor(post.author.id, () => people.mute(post.author.id, true))) && context.mounted) {
            context.toast('{0} is muted'.trf([post.author.name]));
            onGone?.call();
          }
        }, sub: 'They will not know'.tr, arrow: false),
        MenuLine(LucideIcons.flag, 'Report post'.tr, () {
          Navigator.pop(c);
          showReport(context, (why) => context.repos.posts.report(post.id, why));
        }, color: C.red, arrow: false),
      ],
    ]),
  );
}

void showReport(BuildContext context, Future<void> Function(String reason) send) => showSheet<void>(context, (_) => _Report(send));

class _Report extends StatefulWidget {
  const _Report(this.send);
  final Future<void> Function(String) send;
  @override
  State<_Report> createState() => _ReportState();
}

class _ReportState extends State<_Report> {
  String _why = 'spam';
  bool _done = false;
  @override
  Widget build(BuildContext context) => _done
      ? Column(spacing: 12, children: [
          Icon(LucideIcons.circleCheck, size: 56, color: C.teal),
          Bold('Report sent'.tr, size: 20),
          Muted('An admin will review it. We tell you what was decided.'.tr, size: 16, align: TextAlign.center),
          SButton('Done'.tr, () => Navigator.pop(context), wide: true),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
          H2('Why are you reporting this?'.tr),
          for (final e in reportReasons.entries)
            Semantics(
              button: true,
              selected: _why == e.key,
              child: InkWell(onTap: () => setState(() => _why = e.key), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Row(spacing: 12, children: [Icon(_why == e.key ? LucideIcons.circleDot : LucideIcons.circle, size: 23, color: _why == e.key ? C.blue : C.muted), Expanded(child: Text(e.value.tr))]))),
            ),
          gap8,
          AsyncButton('Send report'.tr, () async {
            await widget.send(_why);
            if (mounted) setState(() => _done = true);
          }),
        ]);
}
