import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import 'post_card.dart';

typedef PersonNote = (User user, IconData? icon, Color? color);

/// Who reacted to this post, and how.
void showReactions(BuildContext context, int postId) => showSheet<void>(
      context,
      (c) => _People('Reactions'.tr, 'No reactions yet'.tr, (cursor) async {
        final p = await context.repos.posts.reactions(postId, cursor: cursor);
        return Page([for (final (u, type) in p.items) (u, reactionOf(type)?.icon, reactionOf(type)?.color)], p.next, p.total);
      }),
    );

/// Who comes to an event. A tick marks the ones who are going, a star the interested ones.
void showGuests(BuildContext context, int postId) => showSheet<void>(
      context,
      (c) => _People('Guests'.tr, 'Nobody has answered yet'.tr, (cursor) async {
        final p = await context.repos.posts.eventAnswers(postId, cursor: cursor);
        return Page([for (final (u, answer) in p.items) (u, answer == 'going' ? LucideIcons.check : LucideIcons.star, answer == 'going' ? C.tealFill : C.brownFill)], p.next, p.total);
      }),
    );

/// Who opened my story. A heart marks the ones who liked it.
Future<void> showViewers(BuildContext context, int storyId) => showSheet<void>(
      context,
      (c) => _People('Seen by'.tr, 'Nobody has seen it yet'.tr, (cursor) async {
        final p = await context.repos.stories.viewers(storyId, cursor: cursor);
        return Page([for (final (u, liked) in p.items) (u, liked ? LucideIcons.heart : null, C.redFill)], p.next, p.total);
      }),
    );

class _People extends StatefulWidget {
  const _People(this.title, this.none, this.load);
  final String title, none;
  final Future<Page<PersonNote>> Function(String? cursor) load;
  @override
  State<_People> createState() => _PeopleState();
}

class _PeopleState extends State<_People> {
  final _all = <PersonNote>[];
  String? _next;
  int? _total;
  Object? _error;
  bool _first = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _more() async {
    final p = await widget.load(_next);
    if (mounted) setState(() { _all.addAll(p.items); _next = p.next; _total = p.total; _first = false; });
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      await _more();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H2(_total == null || _total == 0 ? widget.title : '${widget.title} (${num_(_total!)})'),
        if (_error != null) ErrorRetry(_error!, _start) else if (_first) const Busy() else if (_all.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Muted(widget.none, size: 15, align: TextAlign.center)),
        for (final (u, icon, color) in _all)
          PersonRow(u, onTap: () {
            final open = Navigator.of(context).context;
            Navigator.pop(context);
            openProfile(open, u.id);
          }, trailing: icon == null ? null : Container(width: 28, height: 28, decoration: BoxDecoration(shape: BoxShape.circle, color: color), child: Icon(icon, size: 15, color: Colors.white))),
        if (_next != null) AsyncButton('See more'.tr, _more, kind: Btn.quiet, small: true),
      ]);
}
