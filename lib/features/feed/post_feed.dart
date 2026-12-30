import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/post_store.dart';
import '../../widgets/common.dart';
import '../ads/ads.dart';
import 'post_card.dart';

/// Endless list of posts with pull to refresh. [header] scrolls away with the posts.
class PostFeed extends StatefulWidget {
  const PostFeed(this.source, {super.key, this.query, this.header = const [], this.ads = false, this.empty, this.onRefresh, this.controller});
  final String source;
  final Json? query;
  final List<Widget> header;
  final bool ads;
  final String? empty;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;
  @override
  State<PostFeed> createState() => _PostFeedState();
}

class _PostFeedState extends State<PostFeed> {
  final _ids = <int>[];
  String? _next;
  Object? _error;
  bool _loading = false, _first = true;
  int _run = 0;
  late final DataBus _bus = context.bus;
  late int _seen;

  @override
  void initState() {
    super.initState();
    _seen = _bus.version('posts');
    _bus.addListener(_changed);
    _load();
  }

  void _changed() {
    if (_bus.version('posts') != _seen) {
      _seen = _bus.version('posts');
      _load(fresh: true);
    }
  }

  @override
  void didUpdateWidget(PostFeed old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source || '${old.query}' != '${widget.query}') {
      _ids.clear();
      _first = true;
      _load(fresh: true);
    }
  }

  @override
  void dispose() {
    _bus.removeListener(_changed);
    super.dispose();
  }

  Future<void> _load({bool fresh = false}) async {
    if (_loading && !fresh) return;
    final run = ++_run, store = context.posts;
    _loading = true;
    _error = null;
    try {
      final p = await context.repos.posts.list(widget.source, query: widget.query, cursor: fresh ? null : _next);
      if (!mounted || run != _run) return;
      store.put(p.items);
      setState(() {
        if (fresh) _ids.clear();
        // A new post can shift pages, so the same post may come twice.
        _ids.addAll(p.items.map((x) => x.id).where((i) => !_ids.contains(i)));
        _next = p.next;
        _first = false;
      });
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = e);
    } finally {
      if (run == _run) _loading = false;
    }
  }

  Future<void> _refresh() async => Future.wait([_load(fresh: true), if (widget.onRefresh != null) widget.onRefresh!()]);

  @override
  Widget build(BuildContext context) {
    final rules = context.session.ads, after = rules['feed_first_after'] as int? ?? 3, every = rules['feed_every'] as int? ?? 8;
    return RefreshIndicator(
      onRefresh: _refresh,
      color: C.blue,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 900 && _next != null && !_loading && _error == null) _load();
          return false;
        },
        child: CustomScrollView(
          controller: widget.controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverList.list(children: widget.header),
            if (_ids.isEmpty && !_first && _error == null) SliverToBoxAdapter(child: EmptyState(LucideIcons.newspaper, (widget.empty ?? 'No posts yet').tr)),
            SliverList.builder(
              itemCount: _ids.length,
              itemBuilder: (_, i) => Column(key: ValueKey(_ids[i]), children: [
                _Spaced(_ids[i], widget.source.startsWith('/groups/') || widget.source.startsWith('/communities/')),
                if (widget.ads && (i + 1 == after || (i + 1 > after && (i + 1 - after) % every == 0))) AdBox(AdPlace.feed, key: ValueKey('ad$i')),
              ]),
            ),
            SliverToBoxAdapter(child: _error != null ? ErrorRetry(_error!, () => _load(fresh: _ids.isEmpty)) : _first ? const PostsLoading() : _next != null ? const Busy() : const SizedBox(height: 16)),
          ],
        ),
      ),
    );
  }
}

class _Spaced extends StatelessWidget {
  const _Spaced(this.id, this.inPlace);
  final int id;
  final bool inPlace;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: context.posts, builder: (c, _) => c.posts.gone(id) ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(bottom: 8), child: PostCard(id, inPlace: inPlace)));
}
