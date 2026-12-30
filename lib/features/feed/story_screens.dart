import 'dart:async';
import 'dart:math' show pi;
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
import 'people_sheet.dart';
import 'story_canvas.dart';
import 'video_screens.dart';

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
    final s = _story, liked = _liked[s.id] ?? s.liked, layout = StoryLayout.of(s.layout);
    return PopScope(
      onPopInvokedWithResult: (did, _) { if (did) context.bus.bump('stories'); },
      child: Stack(fit: StackFit.expand, children: [
        if (layout != null)
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (_, c) => Align(
                alignment: Alignment.topCenter,
                child: StoryCanvas(
                  layout: layout,
                  background: storyColors[s.background] ?? Colors.black,
                  width: StoryCanvas.widthIn(c),
                  media: s.mediaUrl == null ? null : !s.isVideo ? AppImage(s.mediaUrl, fit: BoxFit.contain) : _video == null ? const SizedBox() : _videoBox(_video!),
                ),
              ),
            ),
          )
        else if (_video != null)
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
          if (_mine)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Material(
                  color: _shade,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () async {
                      _hold();
                      await showViewers(context, s.id);
                      if (context.mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _go();
                    },
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [const Icon(LucideIcons.eye, size: 20, color: Colors.white), Text(s.views == 0 ? 'Not seen yet'.tr : s.views == 1 ? 'Seen by 1 person'.tr : 'Seen by {0} people'.trf([s.views]), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, height: 1.2))])),
                  ),
                ),
              ),
            ),
          if (layout == null && s.mediaUrl != null && s.text.isNotEmpty || !_mine)
            Container(
              width: double.infinity,
              color: _shade,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                    if (layout == null && s.mediaUrl != null && s.text.isNotEmpty) Text(s.text, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600, height: 1.35)),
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

Widget _videoBox(VideoPlayerController v) => Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)));

/// Makes a story: a photo or video that can be moved, resized and turned, with texts on top of it.
class CreateStoryScreen extends StatefulWidget {
  const CreateStoryScreen({super.key});
  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends State<CreateStoryScreen> {
  static const _inks = [(Colors.white, 'White'), (Color(0xFF15181C), 'Black'), (Color(0xFFFFD84D), 'Yellow'), (Color(0xFFFF6B6B), 'Red'), (Color(0xFF6BB8FF), 'Blue'), (Color(0xFF5FE0A6), 'Green')];
  final _layout = StoryLayout(), _writing = TextEditingController();
  String _bg = 'blue';
  XFile? _file;
  bool _isVideo = false, _left = false;
  VideoPlayerController? _video;

  /// Width divided by height of the photo or video.
  double? _aspect;
  double _w = 1;
  double get _h => _w / StoryCanvas.ratio;

  // What the fingers hold now.
  Place? _held;
  double _scale = 1, _angle = 0;
  int _fingers = 0;
  bool _onBin = false;

  // The text that is being written. [_isNew] is not on the page yet.
  StoryText? _edit;
  bool _isNew = false;

  @override
  void dispose() {
    _writing.dispose();
    _video?.dispose();
    super.dispose();
  }

  // ---- photo and video
  Future<void> _pick() async {
    final kind = await showSheet<String>(context, (c) => Column(children: [
          MenuLine(LucideIcons.image, 'Photo'.tr, () => Navigator.pop(c, 'photo'), arrow: false),
          MenuLine(LucideIcons.video, 'Video'.tr, () => Navigator.pop(c, 'video'), arrow: false),
        ]));
    if (kind == null || !mounted) return;
    final f = kind == 'photo' ? await pickPhoto(context) : await pickVideo(context);
    if (f == null || !mounted) return;
    unawaited(_video?.dispose());
    setState(() {
      _file = f;
      _isVideo = kind == 'video';
      _video = null;
      _aspect = null;
      _layout.media = Place();
      _bg = 'black';
    });
    _isVideo ? await _openVideo(f) : _measure(f);
  }

  Future<void> _openVideo(XFile f) async {
    final c = videoController(localUrl(f));
    try {
      await c.initialize();
      if (!mounted || _file != f) return await c.dispose();
      setState(() { _video = c; _aspect = c.value.aspectRatio; });
      await c.setLooping(true);
      await c.play();
    } catch (_) {
      await c.dispose(); // Some formats have no preview; the upload still works.
    }
  }

  void _measure(XFile f) {
    final stream = AppImage.provider(localUrl(f))!.resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener((i, _) {
      if (mounted && _file == f) setState(() => _aspect = i.image.width / i.image.height);
      i.dispose();
      stream.removeListener(l);
    }, onError: (_, _) => stream.removeListener(l));
    stream.addListener(l);
  }

  void _removeMedia() {
    _video?.dispose();
    setState(() { _file = null; _video = null; _aspect = null; _isVideo = false; _layout.media = Place(); _bg = 'blue'; });
  }

  /// Between the whole photo and a full page.
  double get _full => _aspect == null ? 1 : _aspect! > StoryCanvas.ratio ? _aspect! / StoryCanvas.ratio : StoryCanvas.ratio / _aspect!;
  bool get _isFull => _full > 1.01 && _layout.media.scale > _full - .01;
  void _fill() => setState(() => _layout.media = Place(scale: _isFull ? 1 : _full));

  // ---- fingers
  StoryText? _textAt(Offset p) {
    for (final t in _layout.texts.reversed) {
      final size = t.key.currentContext?.size;
      if (size == null) continue;
      final d = Offset(p.dx - t.x * _w, p.dy - t.y * _h), r = Offset.fromDirection(d.direction - t.angle, d.distance);
      // Small words get a wider edge, so that a finger can catch them.
      if (r.dx.abs() <= size.width * t.scale / 2 + 16 && r.dy.abs() <= size.height * t.scale / 2 + 16) return t;
    }
    return null;
  }

  void _start(ScaleStartDetails d) {
    // A second finger joins what the first one already holds.
    if (_fingers == 0 || _held == null) _held = _textAt(d.localFocalPoint) ?? (_file == null ? null : _layout.media);
    _scale = _held?.scale ?? 1;
    _angle = _held?.angle ?? 0;
    final t = _held;
    if (t is StoryText) setState(() => _layout.texts..remove(t)..add(t));
  }

  void _update(ScaleUpdateDetails d) {
    final p = _held;
    if (p == null) return;
    setState(() {
      p.x = (p.x + d.focalPointDelta.dx / _w).clamp(-.5, 1.5);
      p.y = (p.y + d.focalPointDelta.dy / _h).clamp(-.5, 1.5);
      if (d.pointerCount > 1) {
        p.scale = (_scale * d.scale).clamp(p is StoryText ? .4 : .2, p is StoryText ? 5 : 8);
        var a = _angle + d.rotation;
        a -= (a / (2 * pi)).round() * 2 * pi;
        p.angle = a.abs() < .07 ? 0 : a; // Straight is easy to find again.
      }
      _onBin = p is StoryText && (d.localFocalPoint - Offset(_w / 2, _h - 44)).distance < 46;
    });
  }

  void _end(ScaleEndDetails d) {
    _fingers = d.pointerCount;
    if (_fingers > 0) return;
    final p = _held;
    setState(() {
      if (p is StoryText) {
        if (_onBin) _layout.texts.remove(p);
        // Never lost behind the edge or under the name at the top.
        p.x = p.x.clamp(.05, .95);
        p.y = p.y.clamp(.15, .95);
      }
      _held = null;
      _onBin = false;
    });
  }

  // ---- texts
  void _write(StoryText t, {bool isNew = false}) {
    _writing.text = t.text;
    setState(() { _edit = t; _isNew = isNew; });
  }

  void _new([Offset? at]) {
    if (!_room()) return;
    _write(at == null ? StoryText('', y: .45) : StoryText('', x: (at.dx / _w).clamp(.2, .8), y: (at.dy / _h).clamp(.15, .95)), isNew: true);
  }

  bool _room() {
    if (_layout.texts.length < 20) return true;
    context.toast('A story can have 20 texts.'.tr);
    return false;
  }

  void _done() {
    final t = _edit;
    if (t == null) return;
    setState(() {
      t.text = _writing.text.trim();
      if (t.text.isEmpty) {
        _layout.texts.remove(t);
      } else if (_isNew) {
        _layout.texts.add(t);
      }
      _edit = null;
    });
  }

  Future<void> _emoji() async {
    if (!_room()) return;
    final e = await showSheet<String>(context, (c) => Wrap(alignment: WrapAlignment.center, children: [for (final e in ['😀', '😂', '😍', '🥳', '🎉', '❤️', '👍', '🙏', '🔥', '💡', '📚', '🎓', '⚙️', '🔧', '🏗️', '☕', '🌧️', '🇧🇩']) IconButton(onPressed: () => Navigator.pop(c, e), icon: Text(e, style: const TextStyle(fontSize: 30, height: 1.2)))]));
    if (e != null && mounted) setState(() => _layout.texts.add(StoryText(e, scale: 2.2, y: .6)));
  }

  Future<void> _mention() async {
    if (!_room()) return;
    final u = await showSheet<User>(context, (c) => Loader<Page<User>>(load: () => c.repos.people.connections('connected'), builder: (c, p, _) => Column(children: [for (final u in p.items) PersonRow(u, onTap: () => Navigator.pop(c, u))])));
    if (u != null && mounted) setState(() => _layout.texts.add(StoryText('@${u.name}', box: true, y: .7)));
  }

  // ---- leaving
  bool get _changed => _file != null || _layout.texts.isNotEmpty || _writing.text.trim().isNotEmpty && _edit != null;

  Future<void> _close() async {
    if (_changed && !await confirm(context, title: 'Leave this story?'.tr, body: 'What you made will be lost.'.tr, yes: 'Leave'.tr)) return;
    _left = true;
    if (mounted) context.back();
  }

  Future<void> _share() async {
    final r = context.repos, bus = context.bus, mb = context.session.maxVideoMb;
    if (_layout.texts.isEmpty && _file == null) return context.toast('Write something or add a photo first.'.tr);
    final layout = <String, dynamic>{if (_file != null) 'media': _layout.media.toJson(), 'texts': [for (final t in _layout.texts) t.toJson()]}, bg = _bg, file = _file;
    unawaited(_video?.pause());
    int? media;
    if (file != null && _isVideo) {
      final up = VideoUpload(r.media, maxBytes: mb * 1024 * 1024);
      await up.choose(file);
      if (up.stage == UploadStage.tooBig) throw ApiException('This video is over the {0} limit.'.trf([sizeLimit(mb)]), status: 422);
      if (up.stage != UploadStage.ready) throw ApiException('The upload stopped. Try again.', status: 500);
      media = (await up.finish(title: '', description: '')).id;
      up.dispose();
    } else if (file != null) {
      media = (await r.media.send(file, 'image')).id;
    }
    await r.stories.create(layout: layout, background: bg, mediaId: media);
    _left = true;
    bus.bump('stories');
    if (!mounted) return;
    context.toast('Your story is live for {0} hours'.trf([context.session.storyHours]));
    context.back();
  }

  Widget _dot(Color c, String label, bool on, VoidCallback go, {Widget? child}) => Semantics(
        button: true,
        selected: on,
        label: label.tr,
        child: InkWell(customBorder: const CircleBorder(), onTap: go, child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: c, border: Border.all(color: Colors.white, width: on ? 4 : 1.5)), child: child)),
      );

  static const _dark = Color(0x99140810);
  Widget _tool(IconData i, String l, VoidCallback go) => IconBtn(i, l, go, color: Colors.white, bg: _dark);

  Widget _page() => Stack(children: [
        GestureDetector(
          key: const ValueKey('story page'),
          behavior: HitTestBehavior.opaque,
          onScaleStart: _start,
          onScaleUpdate: _update,
          onScaleEnd: _end,
          onTapUp: (d) {
            final t = _textAt(d.localPosition);
            t != null ? _write(t) : _new(d.localPosition);
          },
          child: StoryCanvas(
            layout: _layout,
            background: storyColors[_bg]!,
            width: _w,
            hide: _edit,
            media: _file == null
                ? null
                : !_isVideo
                    ? AppImage(localUrl(_file!), fit: BoxFit.contain)
                    : _video != null
                        ? _videoBox(_video!)
                        : Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(LucideIcons.fileVideo, size: 56, color: Colors.white), Text(_file!.name, style: const TextStyle(color: Colors.white))])),
          ),
        ),
        if (_layout.texts.isEmpty && _file == null && _edit == null) Positioned.fill(child: IgnorePointer(child: Center(child: Text('Tap to write'.tr, style: storyTextStyle(_w, const Color(0xCCFFFFFF)))))),
        if (_held is StoryText)
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: IgnorePointer(child: Center(child: AnimatedContainer(duration: const Duration(milliseconds: 120), width: _onBin ? 70 : 56, height: _onBin ? 70 : 56, decoration: BoxDecoration(shape: BoxShape.circle, color: _onBin ? C.redFill : _dark, border: Border.all(color: Colors.white, width: 1.5)), child: const Icon(LucideIcons.trash2, color: Colors.white)))),
          )
        else if (_file != null && _edit == null)
          Positioned(left: 12, right: 12, bottom: 10, child: IgnorePointer(child: Text('Move with one finger. Resize and turn with two.'.tr, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, shadows: [Shadow(blurRadius: 6)])))),
      ]);

  Widget _editor(StoryText t) => Positioned.fill(
        child: ColoredBox(
          color: const Color(0xB3000000),
          child: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  IconBtn(LucideIcons.squareDashedBottom, 'Colour behind the text', () => setState(() => t.box = !t.box), color: Colors.white, bg: t.box ? C.blueFill : _dark),
                  const Spacer(),
                  SButton.small('Done'.tr, _done, kind: Btn.white),
                ]),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _done,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: MediaQuery.withNoTextScaling(
                        child: TextField(
                          controller: _writing,
                          autofocus: true,
                          maxLines: null,
                          maxLength: 200,
                          textAlign: TextAlign.center,
                          textCapitalization: TextCapitalization.sentences,
                          cursorColor: Colors.white,
                          style: storyTextStyle(_w, t.color),
                          decoration: InputDecoration(hintText: 'Write your story'.tr, hintStyle: storyTextStyle(_w, const Color(0xB3FFFFFF)), counterText: '', filled: t.box, fillColor: plateFor(t.color), border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 10, children: [for (final (c, l) in _inks) _dot(c, l, t.color == c, () => setState(() => t.color = c))]),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _left,
        onPopInvokedWithResult: (did, _) {
          if (did) return;
          _edit != null ? _done() : _close();
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: lightBars.copyWith(systemNavigationBarColor: Colors.black),
          child: Scaffold(
            backgroundColor: Colors.black,
            // The page keeps its size while the keyboard is open, so nothing on it jumps.
            resizeToAvoidBottomInset: false,
            body: Stack(fit: StackFit.expand, children: [
              Column(children: [
                Expanded(
                  child: SafeArea(
                    bottom: false,
                    child: LayoutBuilder(builder: (context, c) {
                      _w = StoryCanvas.widthIn(c);
                      return Stack(alignment: Alignment.center, children: [
                        _page(),
                        Positioned(
                          left: 8,
                          right: 8,
                          top: 8,
                          child: Row(spacing: 6, children: [
                            _tool(LucideIcons.x, 'Close', _close),
                            const Spacer(),
                            if (_file != null) _tool(LucideIcons.imageOff, _isVideo ? 'Remove video' : 'Remove photo', _removeMedia),
                            if (_full > 1.01) _tool(_isFull ? LucideIcons.minimize2 : LucideIcons.maximize2, _isFull ? 'Show all of it' : 'Fill the page', _fill),
                            _tool(LucideIcons.type, 'Add text', _new),
                            _tool(LucideIcons.smile, 'Add sticker', _emoji),
                            _tool(LucideIcons.atSign, 'Mention someone', _mention),
                          ]),
                        ),
                      ]);
                    }),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                      Row(spacing: 9, children: [
                        Expanded(child: Text('Background'.tr, style: const TextStyle(fontSize: 15, color: Colors.white))),
                        _dot(const Color(0xFFB5562A), 'Photo or video', _file != null, _pick, child: const Icon(LucideIcons.image, size: 19, color: Colors.white)),
                        for (final (k, l) in [('black', 'Black'), ('blue', 'Blue'), ('gold', 'Brown'), ('teal', 'Teal')]) _dot(storyColors[k]!, l, _bg == k, () => setState(() => _bg = k)),
                      ]),
                      AsyncButton('Share to story'.tr, _share, kind: Btn.white),
                    ]),
                  ),
                ),
              ]),
              if (_edit != null) Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: Stack(children: [_editor(_edit!)])),
            ]),
          ),
        ),
      );
}
