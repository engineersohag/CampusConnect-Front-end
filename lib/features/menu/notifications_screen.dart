import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _tab = 'all';

  (IconData, Color) _icon(String t) => switch (t) {
        'like' => (LucideIcons.thumbsUp, C.blueFill),
        'comment' => (LucideIcons.messageCircle, C.blueFill),
        'mention' => (LucideIcons.atSign, C.brownFill),
        'connection_request' || 'connection_accepted' => (LucideIcons.userPlus, C.tealFill),
        'group_invite' => (LucideIcons.calendar, C.redFill),
        'group_request' => (LucideIcons.userPlus, C.tealFill),
        'group_post' => (LucideIcons.fileCheck, C.brownFill),
        'review' => (LucideIcons.shieldCheck, C.navy),
        'share' => (LucideIcons.share2, C.tealFill),
        _ => (LucideIcons.bell, C.navy),
      };

  Future<void> _open(AppNotice n) async {
    final s = context.session, r = context.repos.notices, bus = context.bus;
    if (n.link == '/network' || n.link == '/groups') {
      context.go(n.link);
    } else if (n.link.isNotEmpty) {
      context.push(n.link);
    }
    if (n.read) return;
    try {
      await r.read(n.id);
      bus.bump('notices');
      await s.refreshCounts();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Alerts'.tr, back: false, actions: [
          IconBtn(LucideIcons.checkCheck, 'Mark all as read', () => context.attempt(() async {
                final s = context.session, bus = context.bus;
                await context.repos.notices.readAll();
                bus.bump('notices');
                await s.refreshCounts();
              })),
          IconBtn(LucideIcons.settings, 'Notification settings', () => context.push('/settings')),
        ]),
        body: Column(children: [
          TabsRow(const {'all': 'All', 'unread': 'Unread', 'mentions': 'Mentions'}, _tab, (v) => setState(() => _tab = v)),
          Expanded(
            child: Loader<Page<AppNotice>>(
              key: ValueKey(_tab),
              load: () => context.repos.notices.list(filter: _tab),
              topics: const ['notices'],
              builder: (context, p, reload) => RefreshIndicator(
                onRefresh: reload,
                child: ListView(children: [
                  if (p.items.isEmpty) EmptyState(LucideIcons.bell, (_tab == 'unread' ? 'You have read everything' : 'Nothing here yet').tr),
                  for (final n in p.items) _row(n),
                ]),
              ),
            ),
          ),
        ]),
      );

  Widget _row(AppNotice n) {
    final (icon, color) = _icon(n.type);
    final semester = n.type == 'semester';
    return Material(
      key: ValueKey(n.id),
      color: n.read ? C.card : C.tint,
      shape: Border(bottom: BorderSide(color: C.line)),
      child: InkWell(
        onTap: () => _open(n),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(crossAxisAlignment: semester ? CrossAxisAlignment.center : CrossAxisAlignment.start, spacing: 14, children: [
            if (semester)
              SutroBadge(BadgeKind.semester, semester: n.semester ?? 1, size: 52)
            else
              Stack(clipBehavior: Clip.none, children: [
                Avatar(n.actor, size: 52),
                Positioned(right: -4, bottom: -4, child: Container(width: 24, height: 24, decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: C.card, width: 2)), child: Icon(icon, size: 12, color: Colors.white))),
              ]),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: semester ? '${'Congratulations!'.tr} ' : n.actor == null ? '' : '${n.actor!.name} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: semester ? 'You are in the {0} semester. See your new badge'.trf([ordinal(n.semester ?? 1)]) : n.body.tr),
                  ]),
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
                Muted(ago(n.at)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
