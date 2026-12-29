import 'dart:async';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:video_player/video_player.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../state/video_upload.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../auth/verify_screens.dart' show localUrl;
import 'video_screens.dart';

const storyColors = {'blue': C.navy, 'gold': C.brown, 'teal': C.teal};
const _shade = Color(0xB8140810);

/// Plays the stories of one member, then the next member's.
class StoryScreen extends StatelessWidget {
  const StoryScreen(this.userId, {super.key});
  final int userId;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightBars.copyWith(systemNavigationBarColor: Colors.black),
        child: Scaffold(
          backgroundColor: const Color(0xFF14080F),
          resizeToAvoidBottomInset: true,
          body: Loader<List<StoryGroup>>(
            load: () => context.repos.stories.list(),
            waiting: const Center(child: CircularProgressIndicator(color: Colors.white)),
            builder: (context, groups, _) => groups.isEmpty ? Center(child: SButton('Back to feed'.tr, () => context.back(), kind: Btn.white)) : _Player(groups, groups.indexWhere((g) => g.user.id == userId).clamp(0, groups.length - 1)),
          ),
        ),
      );
}

class _Player extends StatefulWidget {
  const _Player(this.groups, this.start);
  final List<StoryGroup> groups;
  final int start;
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 6))..addStatusListener((s) { if (s == AnimationStatus.completed) _move(1); });
  final _reply = TextEditingController(), _focus = FocusNode();
  late int _g = widget.start, _i = 0;
  final _liked = <int, bool>{};
  VideoPlayerController? _video;

  StoryGroup get _group => widget.groups[_g];
  Story get _story => _group.stories[_i];
  bool get _mine => _group.user.id == context.session.me?.id;

  @override
  void initState() {
    super.initState();
    _i = _firstNew(_group);
    _focus.addListener(() => _focus.hasFocus ? _hold() : _go());
    _open();
  }

  int _firstNew(StoryGroup g) { final i = g.stories.indexWhere((s) => !s.seen); return i < 0 ? 0 : i; }

  @override
  void dispose() {
    _clock.dispose();
    _reply.dispose();
    _focus.dispose();
    _video?.dispose();
    super.dispose();
  }

  void _hold() { _clock.stop(); _video?.pause(); }
  void _go() { if (mounted) { _clock.forward(); _video?.play(); } }

  Future<void> _open() async {
    final s = _story;
    _clock..reset()..duration = const Duration(seconds: 6);
    _video?.dispose();
    _video = null;
    unawaited(context.repos.stories.seen(s.id).catchError((_) {}));
    if (s.isVideo && s.mediaUrl != null) {
      final c = videoController(s.mediaUrl!);
      try {
        await c.initialize();
        if (!mounted || _story != s) return await c.dispose();
        setState(() => _video = c);
        _clock.duration = c.value.duration;
        unawaited(c.play());
      } catch (_) {
        await c.dispose();
      }
    }
    if (mounted && _story == s) unawaited(_clock.forward());
  }

  void _move(int by) {
    var g = _g, i = _i + by;
    if (i >= _group.stories.length) { g++; i = 0; }
    if (i < 0) { g--; i = 0; }
    if (g >= widget.groups.length || g < 0) { if (g < 0) return unawaited(_open()); return _close(); }
    setState(() { _g = g; _i = i; });
    _open();
  }

  void _close() {
    context.bus.bump('stories');
    context.back();
  }

  Future<void> _send() async {
    final t = _reply.text.trim();
    if (t.isEmpty) return;
    if (await context.attempt(() => context.repos.stories.reply(_story.id, t)) && mounted) {
      _reply.clear();
      _focus.unfocus();
      context.bus.bump('chats');
      context.toast('Reply sent to {0}'.trf([_group.user.firstName]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _story, liked = _liked[s.id] ?? s.liked;
    return PopScope(
      onPopInvokedWithResult: (did, _) { if (did) context.bus.bump('stories'); },
      child: Stack(fit: StackFit.expand, children: [
        if (_video != null)
          FittedBox(fit: BoxFit.contain, child: SizedBox(width: _video!.value.size.width, height: _video!.value.size.height, child: VideoPlayer(_video!)))
        else if (s.mediaUrl != null && !s.isVideo)
          AppImage(s.mediaUrl)
        else
          Container(color: storyColors[s.background] ?? C.navy, alignment: Alignment.center, padding: const EdgeInsets.all(32), child: Text(s.text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 28, height: 1.35, fontWeight: FontWeight.w700))),
        Row(children: [
          for (final (flex, by, label) in [(1, -1, 'Previous story'), (2, 1, 'Next story')])
            Expanded(flex: flex, child: Semantics(button: true, label: label.tr, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _focus.hasFocus ? _focus.unfocus() : _move(by), onLongPressStart: (_) => _hold(), onLongPressEnd: (_) => _go()))),
        ]),
        Column(children: [
          Container(
            color: const Color(0x73140810),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
                child: Column(spacing: 10, children: [
                  AnimatedBuilder(
                    animation: _clock,
                    builder: (_, _) => Row(spacing: 5, children: [for (var k = 0; k < _group.stories.length; k++) Expanded(child: LinearProgressIndicator(value: k < _i ? 1 : k == _i ? _clock.value : 0, minHeight: 4, color: Colors.white, backgroundColor: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(2)))]),
                  ),
                  Row(spacing: 10, children: [
                    Avatar(_group.user, size: 42),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(_group.user.name, color: Colors.white, lines: 1), Text(ago(s.at), style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.2))])),
                    if (_mine)
                      IconBtn(LucideIcons.trash2, 'Delete story', () async {
                        _hold();
                        if (await confirm(context, title: 'Delete this story?'.tr, body: 'You cannot undo this.'.tr, yes: 'Delete story'.tr) && context.mounted && await context.attempt(() => context.repos.stories.delete(s.id))) {
                          if (mounted) _close();
                        } else {
                          _go();
                        }
                      }, color: Colors.white),
                    IconBtn(LucideIcons.x, 'Close story', _close, color: Colors.white),
                  ]),
                ]),
              ),
            ),
          ),
          const Spacer(),
          if (s.mediaUrl != null && s.text.isNotEmpty || !_mine)
            Container(
              width: double.infinity,
              color: _shade,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    if (s.mediaUrl != null && s.text.isNotEmpty) Text(s.text, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600, height: 1.35)),
                    if (!_mine)
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _reply,
                            focusNode: _focus,
                            onSubmitted: (_) => _send(),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(hintText: 'Reply to {0}'.trf([_group.user.firstName]), hintStyle: const TextStyle(color: Color(0xFFDADDE2)), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(23), borderSide: const BorderSide(color: Colors.white, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(23), borderSide: const BorderSide(color: Colors.white, width: 2))),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconBtn(liked ? Icons.favorite : LucideIcons.heart, liked ? 'Unlike story' : 'Like story', () {
                          setState(() => _liked[s.id] = !liked);
                          context.attempt(() => context.repos.stories.like(s.id, !liked));
                        }, color: liked ? const Color(0xFFFF8A92) : Colors.white, size: 28),
                        IconBtn(LucideIcons.sendHorizontal, 'Send reply', _send, color: Colors.white),
                      ]),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class CreateStoryScreen extends StatefulWidget {
  const CreateStoryScreen({super.key});
  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends State<CreateStoryScreen> {
  final _text = TextEditingController(), _focus = FocusNode();
  String _bg = 'blue';
  XFile? _file;
  bool _isVideo = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _media() async {
    final kind = await showSheet<String>(context, (c) => Column(children: [
          MenuLine(LucideIcons.image, 'Photo'.tr, () => Navigator.pop(c, 'photo'), arrow: false),
          MenuLine(LucideIcons.video, 'Video'.tr, () => Navigator.pop(c, 'video'), arrow: false),
        ]));
    if (kind == null || !mounted) return;
    final f = kind == 'photo' ? await pickPhoto(context) : await pickVideo(context);
    if (f != null && mounted) setState(() { _file = f; _isVideo = kind == 'video'; });
  }

  void _add(String s) {
    _text.text = '${_text.text}$s';
    _focus.requestFocus();
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
  }

  Future<void> _emoji() async {
    final e = await showSheet<String>(context, (c) => Wrap(alignment: WrapAlignment.center, children: [for (final e in ['😀', '😂', '😍', '🥳', '🎉', '❤️', '👍', '🙏', '🔥', '💡', '📚', '🎓', '⚙️', '🔧', '🏗️', '☕', '🌧️', '🇧🇩']) IconButton(onPressed: () => Navigator.pop(c, e), icon: Text(e, style: const TextStyle(fontSize: 30, height: 1.2)))]));
    if (e != null) _add(e);
  }

  Future<void> _mention() async {
    final u = await showSheet<User>(context, (c) => Loader<Page<User>>(load: () => c.repos.people.connections('connected'), builder: (c, p, _) => Column(children: [for (final u in p.items) PersonRow(u, onTap: () => Navigator.pop(c, u))])));
    if (u != null) _add('@${u.name} ');
  }

  Future<void> _share() async {
    final r = context.repos, bus = context.bus, mb = context.session.maxVideoMb;
    if (_text.text.trim().isEmpty && _file == null) return context.toast('Write something or add a photo first.'.tr);
    int? media;
    if (_file != null && _isVideo) {
      final up = VideoUpload(r.media, maxBytes: mb * 1024 * 1024);
      await up.choose(_file!);
      if (up.stage == UploadStage.tooBig) throw ApiException('This video is over the {0} limit.'.trf([sizeLimit(mb)]), status: 422);
      if (up.stage != UploadStage.ready) throw ApiException('The upload stopped. Try again.', status: 500);
      media = (await up.finish(title: '', description: '')).id;
      up.dispose();
    } else if (_file != null) {
      media = (await r.media.send(_file!, 'image')).id;
    }
    await r.stories.create(text: _text.text.trim(), background: _file == null ? _bg : null, mediaId: media);
    bus.bump('stories');
    if (!mounted) return;
    context.toast('Your story is live for {0} hours'.trf([context.session.storyHours]));
    context.back();
  }

  Widget _dot(String key, Widget child, Color c, String label, VoidCallback go, bool on) => Semantics(
        button: true,
        selected: on,
        label: label.tr,
        child: InkWell(customBorder: const CircleBorder(), onTap: go, child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: c, border: Border.all(color: Colors.white, width: on ? 4 : 1.5)), child: child)),
      );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightBars.copyWith(systemNavigationBarColor: Colors.black),
        child: Scaffold(
          backgroundColor: storyColors[_bg],
          body: Stack(fit: StackFit.expand, children: [
            if (_file != null && !_isVideo) AppImage(localUrl(_file!)),
            if (_file != null && _isVideo) Container(color: Colors.black, alignment: Alignment.topCenter, padding: const EdgeInsets.only(top: 160), child: Column(children: [const Icon(LucideIcons.fileVideo, size: 56, color: Colors.white), Text(_file!.name, style: const TextStyle(color: Colors.white))])),
            Column(children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(spacing: 8, children: [
                    IconBtn(LucideIcons.x, 'Close', () => context.back(), color: Colors.white, bg: const Color(0x99140810)),
                    const Spacer(),
                    IconBtn(LucideIcons.type, 'Add text', _focus.requestFocus, color: Colors.white, bg: const Color(0x99140810)),
                    IconBtn(LucideIcons.smile, 'Add sticker', _emoji, color: Colors.white, bg: const Color(0x99140810)),
                    IconBtn(LucideIcons.atSign, 'Mention someone', _mention, color: Colors.white, bg: const Color(0x99140810)),
                  ]),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(color: _shade, borderRadius: BorderRadius.circular(8)),
                      child: TextField(controller: _text, focusNode: _focus, maxLines: null, maxLength: 200, textAlign: TextAlign.center, cursorColor: Colors.white, style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w700, height: 1.35), decoration: InputDecoration(hintText: 'Write your story'.tr, hintStyle: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 27, fontWeight: FontWeight.w700), counterText: '', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none)),
                    ),
                  ),
                ),
              ),
              Container(
                color: const Color(0xD1140810),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                        Row(spacing: 10, children: [
                          Expanded(child: Text('Background'.tr, style: const TextStyle(fontSize: 15))),
                          _dot('photo', const Icon(LucideIcons.image, size: 19, color: Colors.white), const Color(0xFFB5562A), 'Photo or video', _media, _file != null),
                          for (final (k, l) in [('blue', 'Blue'), ('gold', 'Brown'), ('teal', 'Teal')]) _dot(k, const SizedBox(), storyColors[k]!, l, () => setState(() { _bg = k; _file = null; }), _file == null && _bg == k),
                        ]),
                        AsyncButton('Share to story'.tr, _share, kind: Btn.white),
                        Text('Photo or video, gone after {0} hours'.trf([context.session.storyHours]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      );
}
