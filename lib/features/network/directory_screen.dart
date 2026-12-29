import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../ads/ads.dart';
import 'connect_button.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});
  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  String _q = '', _tech = 'all', _year = 'any', _inst = 'mine';
  final _list = <User>[];
  String? _next;
  Object? _error;
  bool _loading = true;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _load(fresh: true);
  }

  Future<void> _load({bool fresh = false}) async {
    if (_loading && !fresh) return;
    final run = ++_run;
    setState(() { _loading = true; _error = null; if (fresh) _list.clear(); });
    try {
      final p = await context.repos.people.alumni(q: _q, technology: _tech == 'all' ? null : _tech, year: _year == 'any' ? null : int.parse(_year), myInstitute: _inst == 'mine', cursor: fresh ? null : _next);
      if (mounted && run == _run) setState(() { _list.addAll(p.items); _next = p.next; });
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = e);
    }
    if (mounted && run == _run) setState(() => _loading = false);
  }

  void _set(VoidCallback f) {
    setState(f);
    _load(fresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final tech = context.session.lists.technologies, now = DateTime.now().year;
    return Scaffold(
      backgroundColor: C.grey,
      appBar: TopBar('Alumni directory'.tr),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600 && _next != null && !_loading && _error == null) _load();
          return false;
        },
        child: CustomScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, slivers: [
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(spacing: 10, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: SearchBox('Name, company or city'.tr, (v) => _set(() => _q = v))),
                ChipsRow({'all': 'All', for (final t in tech) t: t}, _tech, (v) => _set(() => _tech = v)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(spacing: 10, children: [
                    Expanded(child: Pick('Passing year'.tr, _year, ['any', for (var y = now; y > now - 46; y--) '$y'], (v) => _set(() => _year = v!), names: {'any': 'Any year'.tr})),
                    Expanded(child: Pick('Institute'.tr, _inst, const ['mine', 'all'], (v) => _set(() => _inst = v!), names: {'mine': 'My institute'.tr, 'all': 'All institutes'.tr})),
                  ]),
                ),
              ]),
            ),
          ),
          if (!_loading && _error == null && _list.isEmpty) SliverToBoxAdapter(child: EmptyState(LucideIcons.search, 'No alumni match this'.tr, sub: 'Try another year or choose all institutes.'.tr)),
          SliverList.builder(itemCount: _list.length, itemBuilder: (_, i) => Column(key: ValueKey(_list[i].id), children: [_card(_list[i]), if (i == 2 || i == 0 && _list.length < 3 || (i - 2) > 0 && (i - 2) % 10 == 0) const AdBox(AdPlace.alumni)])),
          SliverToBoxAdapter(child: _error != null ? ErrorRetry(_error!, () => _load(fresh: _list.isEmpty)) : _loading ? const Busy() : const SizedBox(height: 16)),
        ]),
      ),
    );
  }

  Widget _card(User u) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => openProfile(context, u.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                Avatar(u, size: 60),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NameRow(u, size: 17),
                    Muted([('${u.technology.tr} ${digits('${u.passingYear ?? ''}')}').trim(), if (u.jobTitle.isNotEmpty) u.jobTitle, if (u.city.isNotEmpty) u.city.tr].join(', ')),
                    if (u.mentoring) Padding(padding: const EdgeInsets.only(top: 3), child: Row(spacing: 6, children: [const Icon(LucideIcons.handHeart, size: 17, color: C.teal), Flexible(child: Text('Open to mentoring'.tr, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.teal)))])),
                    Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, runSpacing: 8, children: [ConnectButton(u), SButton.small('Message'.tr, () => openChatWith(context, u), kind: Btn.plain)])),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
