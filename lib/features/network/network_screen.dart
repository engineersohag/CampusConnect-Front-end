import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../shell.dart';
import 'connect_button.dart';

class NetworkScreen extends StatefulWidget {
  const NetworkScreen({super.key});
  @override
  State<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends State<NetworkScreen> {
  String _tab = 'req';

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: const HomeHeader(),
        body: Column(children: [
          TabsRow(const {'req': 'Requests', 'sug': 'Suggestions', 'con': 'Connected'}, _tab, (v) => setState(() => _tab = v)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => context.bus.bump('network'),
              child: ListView(padding: EdgeInsets.zero, children: [
                Loader<Page<User>>(
                  key: ValueKey(_tab),
                  topics: const ['network'],
                  load: () => _tab == 'sug' ? context.repos.people.suggestions() : context.repos.people.connections(_tab == 'req' ? 'received' : 'connected'),
                  builder: (context, p, _) => switch (_tab) { 'req' => _requests(p), 'sug' => _suggestions(p), _ => _connected(p) },
                ),
                gap8,
                Section(children: [
                  MenuLine(LucideIcons.graduationCap, 'Alumni directory'.tr, () => context.push('/alumni'), sub: 'Find seniors by batch, technology or city'.tr),
                  MenuLine(LucideIcons.building2, 'Communities'.tr, () => context.push('/communities'), sub: 'Your institute and technology'.tr),
                ]),
                const SizedBox(height: 16),
              ]),
            ),
          ),
        ]),
      );

  Widget _none(IconData i, String t, String s) => Container(color: Colors.white, width: double.infinity, child: EmptyState(i, t.tr, sub: s.tr));

  Widget _requests(Page<User> p) => p.items.isEmpty
      ? _none(LucideIcons.userPlus, 'No new requests', 'Look at suggestions to find people you know.')
      : Section(title: p.items.length == 1 ? '1 person wants to connect'.tr : '{0} people want to connect'.trf([p.total ?? p.items.length]), children: [
          for (final u in p.items)
            Container(
              key: ValueKey(u.id),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PersonRow(u),
                Padding(
                  padding: const EdgeInsets.only(left: 64),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    AsyncButton('Accept'.tr, () => _answer(u, 'accept'), small: true),
                    AsyncButton('Ignore'.tr, () => _answer(u, 'ignore'), small: true, kind: Btn.plain),
                  ]),
                ),
              ]),
            ),
        ]);

  Future<void> _answer(User u, String action) async {
    await context.repos.people.connect(u.id, action);
    if (!mounted) return;
    if (action == 'accept') context.toast('You are now connected with {0}'.trf([u.name]));
    context.bus.bump('network');
  }

  Widget _suggestions(Page<User> p) => p.items.isEmpty
      ? _none(LucideIcons.users, 'No suggestions right now', 'Search the alumni directory to find more people.')
      : Section(title: 'From your institute'.tr, children: [
          const SizedBox(height: 12),
          for (var i = 0; i < p.items.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [Expanded(child: _card(p.items[i])), Expanded(child: i + 1 < p.items.length ? _card(p.items[i + 1]) : const SizedBox())])),
            ),
        ]);

  Widget _card(User u) => InkWell(
        onTap: () => openProfile(context, u.id),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
          child: Column(children: [
            SizedBox(height: 82, child: Stack(alignment: Alignment.topCenter, children: [Container(height: 44, color: roleTint(u.role)), Positioned(top: 10, child: Avatar(u, size: 72, ring: Colors.white, ringWidth: 3))])),
            Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 5), child: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            RoleTag(u),
            Padding(padding: const EdgeInsets.fromLTRB(8, 5, 8, 0), child: Muted('${u.technology.tr}${u.passingYear == null ? '' : ' ${digits('${u.passingYear}')}'}', lines: 1)),
            const Spacer(),
            Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: ConnectButton(u, short: true)),
          ]),
        ),
      );

  Widget _connected(Page<User> p) => p.items.isEmpty
      ? _none(LucideIcons.users, 'No connections yet', 'Look at suggestions to find people you know.')
      : Section(title: p.total == 1 ? '1 connection'.tr : '{0} connections'.trf([p.total ?? p.items.length]), children: [for (final u in p.items) PersonRow(u, key: ValueKey(u.id), trailing: IconBtn(LucideIcons.messageCircle, 'Message', () => openChatWith(context, u), color: C.blue))]);
}
