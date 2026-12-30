import 'dart:async';
import 'package:flutter/services.dart';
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
import 'people_sheet.dart';
import 'post_card.dart';

class PostScreen extends StatefulWidget {
  const PostScreen(this.id, {super.key});
  final int id;
  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _text = TextEditingController(), _focus = FocusNode(), _scroll = ScrollController();
  List<Comment>? _comments;
  String? _next;
  Object? _error;
  Comment? _replyTo;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.repos.posts, store = context.posts;
    setState(() => _error = null);
    try {
      final (p, c) = await (repo.one(widget.id), repo.comments(widget.id)).wait;
      store.put([p]);
      if (mounted) setState(() { _comments = c.items; _next = c.next; });
    } on ParallelWaitError catch (e) {
      final errors = e.errors as (AsyncError?, AsyncError?);
      if (mounted) setState(() => _error = (errors.$1 ?? errors.$2)!.error);
    }
  }

  Future<void> _more() async {
    final c = await context.repos.posts.comments(widget.id, cursor: _next);
    if (mounted) setState(() { _comments!.addAll(c.items); _next = c.next; });
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    final parent = _replyTo?.parentId ?? _replyTo?.id;
    await context.attempt(() async {
      final c = await context.repos.posts.comment(widget.id, t, parentId: parent);
      if (!mounted) return;
      context.posts.commented(widget.id);
      setState(() {
        final l = _comments!, at = parent == null ? -1 : l.lastIndexWhere((x) => x.id == parent || x.parentId == parent);
        at < 0 ? l.add(c) : l.insert(at + 1, c);
        _text.clear();
        _replyTo = null;
      });
      if (parent == null) WidgetsBinding.instance.addPostFrameCallback((_) { if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut); });
    });
    if (mounted) setState(() => _sending = false);
  }

  void _like(int i) {
    final c = _comments![i], on = !c.liked;
    setState(() => _comments![i] = c.copy({'liked': on, 'likes_count': c.likes + (on ? 1 : -1)}));
    context.attempt(() => context.repos.posts.likeComment(c.id, on)).then((ok) {
      if (!ok && mounted) setState(() => _comments![i] = c);
    });
  }

  void _edit(Comment c) => showSheet<void>(context, (s) => _EditComment(c.text, (t) async {
        final n = await context.repos.posts.editComment(c.id, t);
        if (mounted) setState(() { final i = _comments!.indexWhere((x) => x.id == c.id); if (i >= 0) _comments![i] = n; });
      }));

  void _options(Comment c) {
    final me = context.session.me?.id, mine = c.author.id == me || context.posts[widget.id]?.author.id == me;
    showSheet<void>(
      context,
      (s) => Column(children: [
        MenuLine(LucideIcons.copy, 'Copy text'.tr, () {
          Navigator.pop(s);
          Clipboard.setData(ClipboardData(text: c.text));
          context.toast('Text copied'.tr);
        }, arrow: false),
        if (c.author.id == me)
          MenuLine(LucideIcons.pencil, 'Edit comment'.tr, () {
            Navigator.pop(s);
            _edit(c);
          }, arrow: false),
        if (mine)
          MenuLine(LucideIcons.trash2, 'Delete comment'.tr, () async {
            Navigator.pop(s);
            if (!await confirm(context, title: 'Delete this comment?'.tr, body: 'Its replies are removed too. You cannot undo this.'.tr, yes: 'Delete comment'.tr) || !mounted) return;
            if (!await context.attempt(() => context.repos.posts.deleteComment(c.id)) || !mounted) return;
            final before = _comments!.length;
            setState(() {
              _comments!.removeWhere((x) => x.id == c.id || x.parentId == c.id);
              if (_replyTo?.id == c.id || _replyTo?.parentId == c.id) _replyTo = null;
            });
            context.posts.uncommented(widget.id, before - _comments!.length);
          }, color: C.red, arrow: false),
      ]),
    );
  }

  Widget _comment(int i) {
    final c = _comments![i], reply = c.parentId != null;
    Widget b(String t, Color color, VoidCallback go) => InkWell(onTap: go, child: Padding(padding: const EdgeInsets.all(10), child: Text(t, style: TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: color))));
    return Padding(
      key: ValueKey(c.id),
      padding: EdgeInsets.fromLTRB(reply ? 60 : 16, 8, 16, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
        InkWell(onTap: () => openProfile(context, c.author.id), child: Avatar(c.author, size: reply ? 34 : 40)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onLongPress: () => _options(c),
              child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: c.author.id == context.session.me?.id ? C.tint : C.grey, borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(12), bottomLeft: Radius.circular(12), bottomRight: Radius.circular(12))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Flexible(child: Bold(c.author.name, size: 15, lines: 1)), const SizedBox(width: 6), RoleTag(c.author)]),
                LinkedText(c.text, style: const TextStyle(fontSize: 15, height: 1.45)),
              ]),
            )),
            Row(children: [
              Padding(padding: const EdgeInsets.only(left: 4), child: Muted(c.edited ? '${ago(c.at, short: true)}, ${'Edited'.tr}' : ago(c.at, short: true))),
              b(c.liked ? 'Liked'.tr : 'Like'.tr, c.liked ? C.blue : C.muted, () => _like(i)),
              b('Reply'.tr, C.muted, () { setState(() => _replyTo = c); _focus.requestFocus(); }),
              if (c.likes > 0) ...[Icon(LucideIcons.thumbsUp, size: 13, color: C.blue), const SizedBox(width: 4), Muted(num_(c.likes))],
              const Spacer(),
              Semantics(button: true, label: 'More options'.tr, child: InkWell(customBorder: const CircleBorder(), onTap: () => _options(c), child: Padding(padding: const EdgeInsets.all(9), child: Icon(LucideIcons.ellipsis, size: 18, color: C.muted)))),
            ]),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = context.select<PostStore, Post?>((s) => s[widget.id]);
    return Scaffold(
      backgroundColor: C.card,
      appBar: TopBar('Post'.tr, actions: [if (post != null) IconBtn(LucideIcons.ellipsis, 'More options', () => showPostOptions(context, post, onGone: () => context.back()))]),
      body: post == null || _error != null && _comments == null
          ? _error == null ? const Busy() : ErrorRetry(_error!, _load)
          : Column(children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(controller: _scroll, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.only(bottom: 16), children: [
                    PostCard(post.id, full: true),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      child: ReactionPicker(
                        selected: post.myReaction,
                        onPick: (k) => reactTo(context, post, k),
                        trailing: InkWell(onTap: () => showShareSheet(context, post), child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Column(spacing: 6, children: [SizedBox(height: 32, child: Icon(LucideIcons.share2, color: C.muted)), Text('Share'.tr, style: TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w600, color: C.muted))]))),
                      ),
                    ),
                    if (post.reactions > 0) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InkWell(onTap: () => showReactions(context, post.id), child: Muted(post.reactions == 1 ? '1 reaction'.tr : '{0} reactions'.trf([post.reactions])))),
                    const Divider(height: 1),
                    Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: Bold(post.comments == 1 ? '1 comment'.tr : '{0} comments'.trf([post.comments]))),
                    if (_comments == null) const Busy() else if (_comments!.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Muted(post.comments == 0 ? 'No comments yet. Write the first one.'.tr : 'Older comments are not in the sample version.'.tr, size: 15, align: TextAlign.center)) else for (var i = 0; i < _comments!.length; i++) _comment(i),
                    if (_next != null) Center(child: AsyncButton('More comments'.tr, _more, kind: Btn.quiet, small: true)),
                  ]),
                ),
              ),
              Material(
                color: C.card,
                shape: Border(top: BorderSide(color: C.line)),
                child: SafeArea(
                  top: false,
                  child: Column(children: [
                    if (_replyTo != null)
                      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 4, 0), child: Row(children: [Expanded(child: Muted('Replying to {0}'.trf([_replyTo!.author.name]))), IconBtn(LucideIcons.x, 'Cancel', () => setState(() => _replyTo = null), size: 18)])),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                      child: Row(spacing: 10, children: [
                        Avatar(context.watch<Session>().me, size: 38),
                        Expanded(child: RoundInput(_text, 'Write a comment'.tr, focus: _focus, onSubmit: _send)),
                        _sending ? const SizedBox(width: 44, height: 44, child: Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.5))) : IconBtn(LucideIcons.sendHorizontal, 'Send comment', _send, color: C.blue),
                      ]),
                    ),
                  ]),
                ),
              ),
            ]),
    );
  }
}

class _EditComment extends StatefulWidget {
  const _EditComment(this.text, this.save);
  final String text;
  final Future<void> Function(String) save;
  @override
  State<_EditComment> createState() => _EditCommentState();
}

class _EditCommentState extends State<_EditComment> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        H2('Edit comment'.tr),
        RoundInput(_text, 'Write a comment'.tr),
        AsyncButton('Save'.tr, () async {
          final t = _text.text.trim();
          if (t.isEmpty) return;
          if (t != widget.text) await widget.save(t);
          if (context.mounted) Navigator.pop(context);
        }),
      ]);
}

/// Rounded text box for comments and messages. Grows up to five lines.
class RoundInput extends StatelessWidget {
  const RoundInput(this.controller, this.hint, {super.key, this.focus, this.onSubmit, this.filled = false, this.onChanged});
  final TextEditingController controller;
  final String hint;
  final FocusNode? focus;
  final VoidCallback? onSubmit;
  final bool filled;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: filled ? BorderSide.none : BorderSide(color: c, width: 1.5));
    return TextField(controller: controller, focusNode: focus, minLines: 1, maxLines: 5, onChanged: onChanged, textCapitalization: TextCapitalization.sentences, style: const TextStyle(fontSize: 16, height: 1.35), decoration: InputDecoration(hintText: hint, filled: filled, fillColor: C.grey, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), border: b(C.border), enabledBorder: b(C.border), focusedBorder: b(C.blue)));
  }
}
