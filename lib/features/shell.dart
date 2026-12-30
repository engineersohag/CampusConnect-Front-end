import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../state/session.dart';
import '../widgets/app_image.dart';
import '../widgets/common.dart';

/// The four main tabs. Also shows a new badge as soon as the member opens the app.
class MainShell extends StatefulWidget {
  const MainShell(this.shell, {super.key});
  final StatefulNavigationShell shell;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate());
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => context.session.refreshCounts());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _celebrate() {
    if (!mounted) return;
    final s = context.session, c = s.me?.celebration;
    if (c == null) return;
    s.me!.j['celebration'] = null; // once only
    unawaited(s.repos.auth.celebrationSeen().catchError((_) {}));
    context.push(switch (c['type']) { 'alumni' => '/alumni/up', 'alumni_verified' => '/alumni/verified', _ => '/semester/${c['semester'] ?? s.me!.semester ?? 1}' });
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: widget.shell, bottomNavigationBar: SutroNav(widget.shell.currentIndex, onTab: (i) {
        final again = i == widget.shell.currentIndex;
        widget.shell.goBranch(i, initialLocation: again);
        if (again && i == 0) context.bus.bump('home top');
      }));
}

class SutroNav extends StatelessWidget {
  /// [current] is null on pages that are not one of the tabs.
  const SutroNav(this.current, {super.key, this.onTab});
  final int? current;
  final ValueChanged<int>? onTab;

  @override
  Widget build(BuildContext context) {
    const paths = ['/home', '/network', '/groups', '/alerts'];
    final unread = context.select<Session, int>((s) => s.unreadNotices);
    Widget item(int? i, IconData icon, String label, {VoidCallback? tap}) {
      final on = i != null && i == current;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            onTap: tap ?? () => onTab != null ? onTab!(i!) : context.go(paths[i!]),
            child: Container(
              height: 57,
              decoration: BoxDecoration(border: Border(top: BorderSide(width: 3, color: on ? C.blue : Colors.transparent))),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 4, children: [
                Stack(clipBehavior: Clip.none, children: [
                  Icon(icon, size: 23, color: on ? C.blue : C.muted),
                  if (i == 3 && unread > 0 && !on) Positioned(right: -4, top: -3, child: Container(width: 11, height: 11, decoration: BoxDecoration(color: C.redFill, shape: BoxShape.circle, border: Border.all(color: C.card, width: 2)))),
                ]),
                Text(label.tr, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 12, height: 1.1, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.blue : C.muted)),
              ]),
            ),
          ),
        ),
      );
    }

    return Material(
      color: C.card,
      shape: Border(top: BorderSide(color: C.line)),
      child: SafeArea(
        top: false,
        child: Row(children: [
          item(0, LucideIcons.house, 'Home'),
          item(1, LucideIcons.users, 'Network'),
          item(null, LucideIcons.squarePlus, 'Post', tap: () => context.push('/create')),
          item(2, LucideIcons.messagesSquare, 'Groups'),
          item(3, LucideIcons.bell, 'Alerts'),
        ]),
      ),
    );
  }
}

/// Header of Home and Network: my picture, search and chats.
class HomeHeader extends StatelessWidget implements PreferredSizeWidget {
  const HomeHeader({super.key});
  @override
  Size get preferredSize => const Size.fromHeight(56);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return HeaderBox(
      padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
      child: Row(children: [
        Semantics(button: true, label: 'Open menu'.tr, child: InkWell(customBorder: const CircleBorder(), onTap: () => context.push('/menu'), child: Avatar(s.me, size: 40))),
        const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: C.tint,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: () => context.push('/search'),
              child: Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [Icon(LucideIcons.search, size: 19, color: C.muted), const SizedBox(width: 8), Expanded(child: Text('Search Sutro'.tr, maxLines: 1, style: TextStyle(color: C.muted)))])),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Stack(children: [
          IconBtn(LucideIcons.messageCircleMore, 'Chats', () => context.push('/chats')),
          if (s.unreadChats > 0)
            Positioned(
              right: 0,
              top: 0,
              child: IgnorePointer(child: Container(constraints: const BoxConstraints(minWidth: 18), height: 18, padding: const EdgeInsets.symmetric(horizontal: 4), decoration: BoxDecoration(color: C.redFill, borderRadius: BorderRadius.circular(9)), alignment: Alignment.center, child: Text(num_(s.unreadChats), textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1, fontWeight: FontWeight.w700)))),
            ),
        ]),
      ]),
    );
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: TopBar('Not found'.tr), body: EmptyState(LucideIcons.search, 'This page is not here'.tr, action: 'Back to feed'.tr, onAction: () => context.go('/home')));
}
