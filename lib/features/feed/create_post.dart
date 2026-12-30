import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../auth/verify_screens.dart' show localUrl;
import 'event_parts.dart';
import 'post_card.dart';

/// What the create page starts with.
class CreateArgs {
  const CreateArgs({this.text = '', this.share, this.groupId, this.communityId, this.placeName, this.start, this.canNotice = false, this.category});
  final String text;
  final Post? share;
  final int? groupId, communityId;
  final String? placeName;

  /// May post a notice or an event in this community.
  final bool canNotice;

  /// Community posts only: help or job.
  final String? category;

  /// photo or poll
  final String? start;
  CreateArgs starting(String s) => CreateArgs(text: text, share: share, groupId: groupId, communityId: communityId, placeName: placeName, start: s, canNotice: canNotice, category: category);
}

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key, this.args = const CreateArgs()});
  final CreateArgs args;
  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  late final _text = TextEditingController(text: widget.args.text);
  final _title = TextEditingController(), _place = TextEditingController(), _question = TextEditingController(), _options = [TextEditingController(), TextEditingController()];
  final _photos = <XFile>[];
  late bool _poll = widget.args.start == 'poll';
  String _audience = 'everyone', _cat = '';
  bool get _titled => _cat == 'notice' || _cat == 'event';
  bool _left = false;
  DateTime? _at;

  /// One draft for each member and each place to write in. Only the words are kept.
  late final String? _draft = widget.args.share != null || widget.args.text.isNotEmpty ? null : 'draft_${context.session.me?.id}_${widget.args.groupId != null ? 'g${widget.args.groupId}' : widget.args.communityId != null ? 'c${widget.args.communityId}' : 'me'}';

  Future<void> _findDraft() async {
    if (_draft == null) return;
    final t = (await SharedPreferences.getInstance()).getString(_draft) ?? '';
    if (t.isEmpty || !mounted || _text.text.isNotEmpty) return;
    setState(() => _text.text = t);
    context.toast('Your draft is back'.tr);
  }

  Future<void> _keep(String? t) async {
    if (_draft == null) return;
    final p = await SharedPreferences.getInstance();
    t == null || t.trim().isEmpty ? await p.remove(_draft) : await p.setString(_draft, t);
  }

  @override
  void initState() {
    super.initState();
    _findDraft();
    if (widget.args.start == 'photo') WidgetsBinding.instance.addPostFrameCallback((_) => _addPhotos());
  }

  @override
  void dispose() {
    for (final c in [_text, _title, _place, _question, ..._options]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhotos() async {
    final f = await pickPhotos(context, limit: 10);
    if (mounted && f.isNotEmpty) setState(() { _photos.addAll(f.take(10 - _photos.length)); _poll = false; });
  }

  bool get _changed => _text.text.trim() != widget.args.text || _photos.isNotEmpty || _question.text.isNotEmpty || _title.text.isNotEmpty || _place.text.isNotEmpty || _at != null;

  Future<void> _post() async {
    final r = context.repos, bus = context.bus, go = GoRouter.of(context), a = widget.args;
    final choices = [for (final o in _options) if (o.text.trim().isNotEmpty) o.text.trim()];
    if (_titled && (_title.text.trim().isEmpty || _text.text.trim().isEmpty)) return context.toast('Write a title and the details.'.tr);
    if (_cat == 'event' && _at == null) return context.toast('Choose the day and time'.tr);
    if (_cat == 'event' && _at!.isBefore(DateTime.now())) return context.toast('Choose a time that is still to come'.tr);
    if (_poll && (_question.text.trim().isEmpty || choices.length < 2)) return context.toast('A poll needs a question and two options.'.tr);
    if (!_poll && _text.text.trim().isEmpty && _photos.isEmpty && a.share == null) return context.toast('Write something or add a photo first.'.tr);
    final media = [for (final p in _photos) (await r.media.send(p, 'image')).id];
    final p = await r.posts.create({
      'text': _text.text.trim(),
      'audience': _audience,
      if (media.isNotEmpty) 'media_ids': media,
      if (_poll) 'poll': {'question': _question.text.trim(), 'options': choices},
      if (a.share != null) 'shared_post_id': a.share!.id,
      'group_id': ?a.groupId,
      'community_id': ?a.communityId,
      if (_cat.isNotEmpty) 'category': _cat,
      if (_titled) 'title': _title.text.trim(),
      if (_cat == 'event') 'event_at': _at!.toUtc().toIso8601String(),
      if (_cat == 'event') 'event_place': _place.text.trim(),
    });
    _left = true;
    unawaited(_keep(null));
    bus.bump('posts');
    if (!mounted) return;
    context.toast((p.waiting ? 'Sent. A group admin checks it first.' : 'Your post is live').tr);
    a.groupId == null && a.communityId == null ? go.go('/home') : context.back();
  }

  Future<void> _close() async {
    if (_changed && _draft != null && _text.text.trim().isNotEmpty) {
      final more = _photos.isNotEmpty || _question.text.isNotEmpty || _title.text.isNotEmpty;
      final save = await showSheet<bool>(
        context,
        (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          H1('Keep this for later?'.tr, size: 20),
          const SizedBox(height: 6),
          Muted((more ? 'Only the text is kept. Photos, polls and titles are not.' : 'You find it here the next time you write.').tr, size: 16),
          const SizedBox(height: 18),
          SButton('Save draft'.tr, () => Navigator.pop(c, true)),
          const SizedBox(height: 8),
          SButton('Delete it'.tr, () => Navigator.pop(c, false), kind: Btn.danger),
          const SizedBox(height: 8),
          SButton('Keep writing'.tr, () => Navigator.pop(c), kind: Btn.quiet),
        ]),
      );
      if (save == null) return;
      await _keep(save ? _text.text : null);
    } else if (_changed && !await confirm(context, title: 'Leave without posting?'.tr, body: 'What you wrote will be lost.'.tr, yes: 'Leave'.tr)) {
      return;
    } else if (!_changed) {
      await _keep(null);
    }
    _left = true;
    if (mounted) context.back();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<Session>().me, a = widget.args;
    Widget tool(IconData i, String l, Color c, VoidCallback go) => Expanded(child: InkWell(onTap: go, child: Container(constraints: const BoxConstraints(minHeight: 52), child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 7, children: [Icon(i, size: 23, color: c), Text(l.tr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.muted))]))));
    return PopScope(
      canPop: _left,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        if (_changed) {
          _close();
        } else {
          _left = true;
          context.back();
        }
      },
      child: Scaffold(
        appBar: TopBar('Create post'.tr, sub: a.placeName == null ? null : 'in {0}'.trf([a.placeName]), onBack: _close, actions: [AsyncButton('Post'.tr, _post, small: true, kind: Btn.primary), const SizedBox(width: 8)]),
        body: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.symmetric(vertical: 16), children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(spacing: 12, children: [Avatar(me, size: 50), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(me?.name ?? ''), Muted(a.placeName == null ? 'Who can see this post?'.tr : a.placeName!)]))])),
          if (a.groupId == null && a.communityId == null) Padding(padding: const EdgeInsets.only(top: 14), child: ChipsRow(const {'everyone': 'Everyone', 'institute': 'My institute', 'connections': 'Connections'}, _audience, (v) => setState(() => _audience = v), pad: 16)),
          if (a.communityId != null || (a.groupId != null && a.share == null)) ...[
            Padding(padding: const EdgeInsets.only(top: 14), child: ChipsRow(a.groupId != null ? const {'': 'Normal post', 'event': 'Event'} : {'': 'Normal post', 'help': 'Study help', 'job': 'Job news', if (a.canNotice) 'notice': 'Notice', if (a.canNotice) 'event': 'Event'}, _cat, (v) => setState(() { _cat = v; if (_titled) _poll = false; }), pad: 16)),
            if (_titled) Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: Field('Title'.tr, _title, hint: (_cat == 'event' ? 'For example: Batch reunion' : 'For example: Lab closed on Sunday').tr, maxLength: 160)),
            if (_cat == 'event') Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: EventFields(at: _at, place: _place, onPick: (d) => setState(() => _at = d))),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(controller: _text, minLines: _photos.isEmpty && !_poll && a.share == null ? 6 : 3, maxLines: null, maxLength: 5000, textCapitalization: TextCapitalization.sentences, autofocus: a.start == null && a.text.isEmpty, style: const TextStyle(fontSize: 19, height: 1.45), decoration: InputDecoration(hintText: 'What do you want to share?'.tr, hintStyle: TextStyle(fontSize: 19, color: C.muted), counterText: '', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero)),
          ),
          if (a.share != null) SharedPost(a.share!),
          for (final p in _photos)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Stack(children: [ClipRRect(borderRadius: BorderRadius.circular(8), child: AppImage(localUrl(p), height: 210, width: double.infinity)), Positioned(right: 8, top: 8, child: IconBtn(LucideIcons.x, 'Remove photo', () => setState(() => _photos.remove(p)), color: Colors.white, bg: C.scrim))]),
            ),
          if (_poll)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: C.border, width: 1.5)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                Field('Poll question'.tr, _question, hint: 'For example: Which day suits you?'.tr, maxLength: 200),
                for (final (i, o) in _options.indexed) Field('Option {0}'.trf([i + 1]), o, hint: 'Write a choice'.tr, maxLength: 80),
                if (_options.length < 6) SButton.small('Add an option'.tr, () => setState(() => _options.add(TextEditingController())), icon: LucideIcons.plus, kind: Btn.quiet),
              ]),
            ),
        ]),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Material(
            color: C.card,
            shape: Border(top: BorderSide(color: C.line)),
            child: SafeArea(
              top: false,
              child: Row(children: [
                tool(LucideIcons.image, 'Photo', C.blue, _addPhotos),
                if (!_titled) tool(LucideIcons.video, 'Video', C.teal, () { _left = true; context.pushReplacement('/video-upload', extra: CreateArgs(text: _text.text, groupId: a.groupId, communityId: a.communityId, placeName: a.placeName, category: _titled || _cat.isEmpty ? null : _cat)); }),
                if (!_titled) tool(LucideIcons.chartNoAxesColumn, 'Poll', C.brown, () => setState(() { _poll = !_poll; if (_poll) _photos.clear(); })),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
