import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/repositories.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../ads/ads.dart';
import '../feed/post_card.dart';
import '../groups/group_screens.dart';
import '../network/connect_button.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _text = TextEditingController();
  String _q = '', _tab = 'all';
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => _recent = p.getStringList('recent_searches') ?? []); });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _store(List<String> l) async {
    setState(() => _recent = l);
    await (await SharedPreferences.getInstance()).setStringList('recent_searches', l);
  }

  void _remember() {
    if (_q.length > 1) _store([_q, ..._recent.where((x) => x != _q)].take(8).toList());
  }

  void _use(String q) {
    _text.text = q;
    setState(() => _q = q);
    _remember();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: HeaderBox(
          padding: const EdgeInsets.fromLTRB(4, 0, 14, 0),
          child: Row(children: [IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back()), Expanded(child: SearchBox('Search people, groups, posts'.tr, (v) => setState(() => _q = v), controller: _text, autofocus: true, onSubmit: (v) => _use(v.trim())))]),
        ),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(color: Colors.white, shape: const Border(bottom: BorderSide(color: C.line)), child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: ChipsRow(const {'all': 'All', 'ppl': 'People', 'grp': 'Groups', 'vid': 'Videos', 'pst': 'Posts'}, _tab, (v) => setState(() => _tab = v)))),
          Expanded(child: _q.isEmpty ? _start() : _results()),
        ]),
      );

  Widget _start() => ListView(children: [
        if (_recent.isEmpty) EmptyState(LucideIcons.search, 'Search for a person, batch or topic'.tr, sub: 'For example: Electrical 2016'.tr),
        if (_recent.isNotEmpty)
          Section(title: 'Recent searches'.tr, trailing: LinkText('Clear'.tr, () => _store([])), children: [
            for (final r in _recent) InkWell(onTap: () => _use(r), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Row(spacing: 12, children: [const Icon(LucideIcons.history, size: 20, color: C.muted), Expanded(child: Text(r))]))),
          ]),
        gap8,
        const AdBox(AdPlace.search),
      ]);

  Widget _results() => Loader<SearchResult>(
        key: ValueKey(_q),
        load: () => context.repos.people.search(_q),
        builder: (context, d, _) {
          bool on(String t) => _tab == 'all' || _tab == t;
          final all = _tab == 'all';
          final parts = [
            if (on('ppl') && d.people.isNotEmpty) Section(title: 'People'.tr, children: [for (final u in all ? d.people.take(4) : d.people) PersonRow(u, key: ValueKey(u.id), trailing: ConnectButton(u, short: true), onTap: () { _remember(); openProfile(context, u.id); })]),
            if (on('grp') && d.groups.isNotEmpty) Section(title: 'Groups'.tr, children: [for (final g in all ? d.groups.take(4) : d.groups) PlaceRow(cover: g.cover, title: g.name, sub: membersText(g.members), onTap: () { _remember(); context.push('/group/${g.id}'); })]),
            if (on('vid') && d.videos.isNotEmpty) Section(title: 'Videos'.tr, children: [for (final v in all ? d.videos.take(2) : d.videos) Padding(padding: const EdgeInsets.only(top: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [VideoThumb(thumb: v.thumb, seconds: v.seconds, height: 180, onTap: () { _remember(); context.push('/video/${v.id}'); }), Bold(v.title)]))]),
            if (on('pst') && d.posts.isNotEmpty)
              Section(title: 'Posts'.tr, children: [
                for (final p in all ? d.posts.take(4) : d.posts)
                  InkWell(
                    onTap: () { _remember(); context.push('/post/${p.id}'); },
                    child: Padding(padding: const EdgeInsets.only(top: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Avatar(p.author, size: 44), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(p.author.name), Text(p.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)), Muted(p.reactions == 1 ? '1 reaction'.tr : '{0} reactions'.trf([p.reactions]))]))])),
                  ),
              ]),
          ];
          return ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
            if (parts.isEmpty) EmptyState(LucideIcons.search, 'Nothing found for "{0}"'.trf([_q]), sub: 'Check the spelling or try fewer words.'.tr),
            for (final (i, p) in parts.indexed) ...[p, gap8, if (i == 0 && all) const AdBox(AdPlace.search)],
          ]);
        },
      );
}
