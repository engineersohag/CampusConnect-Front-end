import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../groups/group_screens.dart' show CheckPerson;

class ChatFace extends StatelessWidget {
  const ChatFace(this.chat, {super.key, this.size = 54});
  final Chat chat;
  final double size;
  @override
  Widget build(BuildContext context) => chat.isGroup ? DuoAvatar(chat.people, size: size) : Avatar(chat.people.firstOrNull, size: size, online: chat.people.firstOrNull?.online ?? false);
}

String messagePreview(BuildContext context, Chat c) {
  final m = c.last;
  if (m == null) return 'No messages yet'.tr;
  final mine = m.sender.id == context.session.me?.id;
  if (m.type != 'text') {
    final what = switch (m.type) { 'image' => 'a photo', 'video' => 'a video', _ => 'a voice message' }.tr;
    return mine ? 'You sent {0}'.trf([what]) : '{0} sent {1}'.trf([m.sender.firstName, what]);
  }
  return mine ? '${'You'.tr}: ${m.text}' : c.isGroup ? '${m.sender.firstName}: ${m.text}' : m.text;
}

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  String _tab = 'all', _q = '';
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('Chats'.tr, actions: [IconBtn(LucideIcons.squarePen, 'New chat', () => context.push('/chat/new'), color: C.blue)]),
        body: Loader<List<Chat>>(
          load: () => context.repos.chats.list(),
          topics: const ['chats'],
          builder: (context, all, reload) {
            final online = [for (final c in all) if (!c.isGroup && (c.people.firstOrNull?.online ?? false)) c];
            final l = all.where((c) => (_tab == 'all' || c.isGroup == (_tab == 'grp')) && c.title.toLowerCase().contains(_q.toLowerCase())).toList();
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
                Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), child: SearchBox('Search chats'.tr, (v) => setState(() => _q = v))),
                if (online.isNotEmpty && _q.isEmpty)
                  SizedBox(
                    height: 96,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 9), children: [
                      for (final c in online) InkWell(onTap: () => context.push('/chat/${c.id}'), child: SizedBox(width: 70, child: Column(spacing: 4, children: [const SizedBox(height: 0), ChatFace(c, size: 56), Text(c.people.first.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.3))]))),
                    ]),
                  ),
                TabsRow(const {'all': 'All', 'one': 'People', 'grp': 'Groups'}, _tab, (v) => setState(() => _tab = v)),
                if (l.isEmpty) EmptyState(LucideIcons.messageCircle, 'No chats here'.tr, sub: 'Start one with someone you know.'.tr, action: 'New chat'.tr, onAction: () => context.push('/chat/new')),
                for (final c in l)
                  InkWell(
                    key: ValueKey(c.id),
                    onTap: () => context.push('/chat/${c.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(spacing: 12, children: [
                        ChatFace(c),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: c.unread > 0 ? FontWeight.w700 : FontWeight.w600, height: 1.3)),
                            Text(messagePreview(context, c), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.35, fontWeight: c.unread > 0 ? FontWeight.w600 : FontWeight.w400, color: c.unread > 0 ? C.ink : C.muted)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, spacing: 5, children: [
                          Muted(c.last == null ? '' : ago(c.last!.at, short: true), size: 13),
                          if (c.unread > 0)
                            Container(constraints: const BoxConstraints(minWidth: 20), height: 20, padding: const EdgeInsets.symmetric(horizontal: 6), alignment: Alignment.center, decoration: BoxDecoration(color: c.muted ? C.mutedFill : C.blueFill, borderRadius: BorderRadius.circular(10)), child: Text(num_(c.unread), textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1, fontWeight: FontWeight.w700)))
                          else
                            SizedBox(height: 20, child: c.muted ? Icon(LucideIcons.bellOff, size: 15, color: C.muted) : null),
                        ]),
                      ]),
                    ),
                  ),
              ]),
            );
          },
        ),
      );
}

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});
  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final _ids = <int>{}, _name = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TopBar('New chat'.tr),
        body: Loader<Page<User>>(
          load: () => context.repos.people.connections('connected'),
          builder: (context, p, _) => ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), children: [
            SearchBox('Search your connections'.tr, (v) => setState(() => _q = v.toLowerCase())),
            const SizedBox(height: 12),
            Muted('Choose one person for a private chat, or more for a group chat.'.tr, size: 15),
            if (_ids.length > 1) Padding(padding: const EdgeInsets.only(top: 12), child: Field('Group chat name'.tr, _name, hint: 'For example: Project team'.tr, optional: true, maxLength: 60)),
            gap8,
            if (p.items.isEmpty) EmptyState(LucideIcons.users, 'No connections yet'.tr, sub: 'Connect with people first, then you can chat.'.tr, action: 'Find people'.tr, onAction: () => context.go('/network')),
            for (final u in p.items)
              if (u.name.toLowerCase().contains(_q)) CheckPerson(u, _ids.contains(u.id), () => setState(() => _ids.contains(u.id) ? _ids.remove(u.id) : _ids.add(u.id))),
          ]),
        ),
        bottomNavigationBar: Footer(children: [
          AsyncButton((_ids.length > 1 ? 'Start group chat' : 'Start chat').tr, _ids.isEmpty ? null : () async {
            final bus = context.bus;
            final c = await context.repos.chats.open(_ids.toList(), name: _name.text.trim());
            bus.bump('chats');
            if (context.mounted) context.pushReplacement('/chat/${c.id}');
          }),
        ]),
      );
}
