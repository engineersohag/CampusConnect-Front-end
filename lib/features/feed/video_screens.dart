import 'dart:async';
import 'dart:io' show File;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/post_store.dart';
import '../../state/video_upload.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../ads/ads.dart';
import '../auth/verify_screens.dart' show localUrl;
import 'create_post.dart';
import 'post_card.dart';

VideoPlayerController videoController(String url) => url.startsWith('file:') && !kIsWeb ? VideoPlayerController.file(File(url.substring(5))) : VideoPlayerController.networkUrl(Uri.parse(url));

class VideoUploadScreen extends StatefulWidget {
  const VideoUploadScreen({super.key, this.args = const CreateArgs()});
  final CreateArgs args;
  @override
  State<VideoUploadScreen> createState() => _VideoUploadScreenState();
}

class _VideoUploadScreenState extends State<VideoUploadScreen> {
  late final _up = VideoUpload(context.repos.media, maxBytes: context.session.maxVideoMb * 1024 * 1024);
  late final _title = TextEditingController(), _about = TextEditingController(text: widget.args.text);
  VideoPlayerController? _preview;

  @override
  void dispose() {
    _up.dispose();
    _title.dispose();
    _about.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final f = await pickVideo(context);
    if (f == null || !mounted) return;
    unawaited(_up.choose(f));
    unawaited(_open(f));
  }

  Future<void> _open(XFile f) async {
    final old = _preview;
    _preview = null;
    await old?.dispose();
    final c = videoController(localUrl(f));
    try {
      await c.initialize();
      if (!mounted) return await c.dispose();
      setState(() => _preview = c);
    } catch (_) {
      await c.dispose(); // Some formats have no preview; the upload still works.
    }
  }

  Future<void> _post() async {
    final r = context.repos, bus = context.bus, go = GoRouter.of(context), a = widget.args;
    if (_title.text.trim().isEmpty) return context.toast('Write a title for your video.'.tr);
    final m = await _up.finish(title: _title.text.trim(), description: _about.text.trim(), duration: _preview?.value.duration.inSeconds ?? 0);
    final p = await r.posts.create({'text': _about.text.trim().isEmpty ? _title.text.trim() : _about.text.trim(), 'audience': 'everyone', 'media_ids': [m.id], 'group_id': ?a.groupId, 'community_id': ?a.communityId, 'category': ?a.category});
    bus.bump('posts');
    if (!mounted) return;
    context.toast((p.waiting ? 'Sent. A group admin checks it first.' : 'Your video is live').tr);
    a.groupId == null && a.communityId == null ? go.go('/home') : context.back();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _up,
        builder: (context, _) {
          final pct = (_up.progress * 100).floor(), file = _up.file;
          return Scaffold(
            appBar: TopBar('Share a video'.tr, onBack: () async {
              if (_up.stage != UploadStage.empty && _up.stage != UploadStage.tooBig && !await confirm(context, title: 'Stop this upload?'.tr, body: 'The video will not be posted.'.tr, yes: 'Stop upload'.tr)) return;
              if (context.mounted) context.back();
            }),
            body: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
              SizedBox(
                height: 220,
                child: _up.stage == UploadStage.empty
                    ? Material(color: C.tint, child: InkWell(onTap: _choose, child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [const Icon(LucideIcons.video, size: 42, color: C.blue), Text('Choose a video'.tr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), Muted('MP4 or MOV, up to {0}'.trf([sizeLimit(context.session.maxVideoMb)]))])))
                    : Container(
                        color: const Color(0xFF0A1420),
                        alignment: Alignment.center,
                        child: _preview == null
                            ? const Icon(LucideIcons.fileVideo, size: 48, color: Colors.white)
                            : Stack(fit: StackFit.expand, children: [
                                FittedBox(fit: BoxFit.contain, child: SizedBox(width: _preview!.value.size.width, height: _preview!.value.size.height, child: VideoPlayer(_preview!))),
                                Positioned(left: 12, bottom: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: C.scrim, borderRadius: BorderRadius.circular(4)), child: Text(duration(_preview!.value.duration.inSeconds), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)))),
                              ]),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                  ...switch (_up.stage) {
                    UploadStage.empty => const <Widget>[],
                    UploadStage.uploading || UploadStage.paused || UploadStage.failed => [
                        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: Bold((_up.stage == UploadStage.uploading ? 'Uploading' : _up.stage == UploadStage.paused ? 'Paused' : 'Upload stopped').tr, size: 18)), Text('${num_(pct)}%', style: const TextStyle(fontSize: 30, height: 1, fontWeight: FontWeight.w700, color: C.blue))]),
                          LinearProgressIndicator(value: _up.progress, minHeight: 10, borderRadius: BorderRadius.circular(5), color: C.blue, backgroundColor: const Color(0xFFD9E3EE), semanticsLabel: 'Upload progress'.tr),
                          Muted('${file!.name}, ${fileSize(_up.size)}. ${(_up.stage == UploadStage.uploading ? 'If your internet drops, the upload continues from where it stopped.' : _up.stage == UploadStage.paused ? 'Your uploaded part is kept for 24 hours.' : 'Check your internet. Nothing you uploaded is lost.').tr}', size: 15),
                          Row(spacing: 10, children: [_up.stage == UploadStage.uploading ? SButton.small('Pause'.tr, _up.pause, kind: Btn.plain) : SButton.small('Continue upload'.tr, _up.resume, kind: Btn.primary), SButton.small('Change video'.tr, _choose, kind: Btn.quiet)]),
                        ]),
                      ],
                    UploadStage.tooBig => [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: C.redTint, borderRadius: BorderRadius.circular(8)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [Bold('This video is {0}. The limit is {1}.'.trf([fileSize(_up.size), sizeLimit(context.session.maxVideoMb)]), color: const Color(0xFF7D141B)), Text('Trim it or choose a lower quality file.'.tr, style: const TextStyle(fontSize: 15, color: Color(0xFF7D141B))), SButton.small('Choose another video'.tr, _choose, kind: Btn.danger)]),
                        ),
                      ],
                    UploadStage.ready => [Note(LucideIcons.circleCheck, 'Video is ready to post'.tr, bg: C.tealTint, fg: C.tealInk)],
                  },
                  Field('Title'.tr, _title, hint: 'For example: How a transformer works'.tr, maxLength: 120),
                  Field('Description'.tr, _about, lines: 3, optional: true, hint: 'What will people learn from this video?'.tr),
                ]),
              ),
            ]),
            bottomNavigationBar: Footer(children: [
              switch (_up.stage) {
                UploadStage.ready => AsyncButton('Post video'.tr, _post),
                UploadStage.empty || UploadStage.tooBig => SButton('Choose a video first'.tr, null),
                _ => SButton('Finish the upload to post'.tr, null),
              },
            ]),
          );
        },
      );
}

/// Plays the real file when there is one. Sample videos have no file, so their clock runs over a picture.
class PlayerBox extends StatefulWidget {
  const PlayerBox(this.video, {super.key});
  final VideoItem video;
  @override
  State<PlayerBox> createState() => _PlayerBoxState();
}

class _PlayerBoxState extends State<PlayerBox> {
  VideoPlayerController? _c;
  Timer? _clock;
  bool _playing = false, _loading = false, _failed = false, _full = false;
  double _at = 0;
  double _speed = 1;

  bool get _sample => widget.video.url.isEmpty;
  double get _length => _c?.value.isInitialized ?? false ? _c!.value.duration.inMilliseconds / 1000 : widget.video.seconds.toDouble();

  @override
  void dispose() {
    _clock?.cancel();
    _c?.dispose();
    if (_full) _leaveFull();
    super.dispose();
  }

  void _tick() {
    final v = _c!.value;
    if (mounted) setState(() { _at = v.position.inMilliseconds / 1000; _playing = v.isPlaying; _failed = v.hasError; });
  }

  Future<void> _toggle() async {
    if (_sample) {
      setState(() => _playing = !_playing);
      _clock?.cancel();
      if (_playing) {
        _clock = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {
              _at += .5 * _speed;
              if (_at >= _length) { _at = 0; _playing = false; _clock!.cancel(); }
            }));
      }
      return;
    }
    if (_loading) return;
    if (_c == null) {
      if (widget.video.url.startsWith('http') && context.session.settings['video_wifi_only'] == true) {
        final net = await Connectivity().checkConnectivity();
        if (!mounted) return;
        if (net.contains(ConnectivityResult.mobile) && !net.contains(ConnectivityResult.wifi)) {
          final go = await showSheet<bool>(context, (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [Bold('You are on mobile data'.tr, size: 20), Muted('Your settings play videos on Wi-Fi only.'.tr, size: 16), SButton('Play this one'.tr, () => Navigator.pop(c, true)), SButton('Not now'.tr, () => Navigator.pop(c), kind: Btn.quiet)]));
          if (go != true) return;
        }
      }
      setState(() { _loading = true; _failed = false; });
      final c = videoController(widget.video.url);
      try {
        await c.initialize();
        if (!mounted) return await c.dispose();
        _c = c..addListener(_tick);
      } catch (_) {
        await c.dispose();
        if (mounted) setState(() { _loading = false; _failed = true; });
        return;
      }
      setState(() => _loading = false);
    }
    _c!.value.isPlaying ? await _c!.pause() : await _c!.play();
  }

  void _seek(double s) {
    setState(() => _at = s);
    _c?.seekTo(Duration(milliseconds: (s * 1000).round()));
  }

  void _changeSpeed() => showSheet<void>(context, (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H2('Playback speed'.tr),
        for (final s in [.5, .75, 1.0, 1.25, 1.5, 2.0])
          MenuLine(s == _speed ? LucideIcons.circleDot : LucideIcons.circle, s == 1 ? 'Normal'.tr : '${digits('$s')}x', () {
            Navigator.pop(c);
            setState(() => _speed = s);
            _c?.setPlaybackSpeed(s);
          }, arrow: false),
      ]));

  void _leaveFull() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  Future<void> _fullScreen() async {
    _full = true;
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      pageBuilder: (c, _, _) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(child: GestureDetector(onTap: _toggle, child: _picture(BoxFit.contain))),
          Positioned(left: 12, top: 12, child: SafeArea(child: IconBtn(LucideIcons.arrowLeft, 'Back', () => Navigator.pop(c), color: Colors.white, bg: C.scrim))),
        ]),
      ),
    ));
    _full = false;
    _leaveFull();
  }

  Widget _picture(BoxFit fit) => _c != null
      ? FittedBox(fit: fit, clipBehavior: Clip.hardEdge, child: SizedBox(width: _c!.value.size.width, height: _c!.value.size.height, child: VideoPlayer(_c!)))
      : widget.video.thumb == null ? Container(color: C.navy) : AppImage(widget.video.thumb, fit: fit);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightBars.copyWith(systemNavigationBarColor: Colors.white, systemNavigationBarIconBrightness: Brightness.dark),
        child: Material(
          color: const Color(0xFF0A1420),
          child: SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(children: [IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back(), color: Colors.white), const Spacer(), IconBtn(LucideIcons.settings2, 'Playback speed', _changeSpeed, color: Colors.white), IconBtn(LucideIcons.maximize, 'Full screen', _fullScreen, color: Colors.white)]),
              ),
              Semantics(
                button: true,
                label: 'Play or pause'.tr,
                child: GestureDetector(
                  onTap: _toggle,
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: Stack(fit: StackFit.expand, alignment: Alignment.center, children: [
                      _picture(_c == null ? BoxFit.cover : BoxFit.contain),
                      if (_failed) Center(child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.scrim, borderRadius: BorderRadius.circular(8)), child: Text('This video did not load. Tap to try again.'.tr, style: const TextStyle(color: Colors.white)))) else if (_loading) const Center(child: CircularProgressIndicator(color: Colors.white)) else if (!_playing) const Center(child: PlayDisc(size: 72)),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  child: Row(children: [
                    IconBtn(_playing ? LucideIcons.pause : LucideIcons.play, 'Play or pause', _toggle, color: Colors.white),
                    Text(duration(_at.floor())),
                    Expanded(child: SliderTheme(data: const SliderThemeData(trackHeight: 5, activeTrackColor: C.gold, inactiveTrackColor: Color(0xFF4A5666), thumbColor: C.gold, thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7)), child: Slider(value: _at.clamp(0, _length <= 0 ? 1 : _length), max: _length <= 0 ? 1 : _length, onChanged: _seek, label: 'Position'.tr))),
                    Text(duration(_length.floor())),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

class VideoScreen extends StatelessWidget {
  const VideoScreen(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        body: Loader<(VideoItem, bool)>(
          load: () async {
            final r = context.repos, store = context.posts;
            final v = await r.posts.video(id);
            if (v.postId == 0) return (v, false);
            store.put([await r.posts.one(v.postId)]);
            return (v, true);
          },
          waiting: Column(children: [SafeArea(child: Align(alignment: Alignment.centerLeft, child: IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back()))), const Busy()]),
          builder: (context, d, _) {
            final v = d.$1, post = d.$2 ? context.select<PostStore, Post?>((s) => s[v.postId]) : null;
            return Column(children: [
              PlayerBox(v),
              Expanded(
                child: ListView(padding: EdgeInsets.zero, children: [
                  Section(children: [
                    H1(v.title, size: 21),
                    Muted(v.views == 1 ? '1 view, {0}'.trf([ago(v.at).toLowerCase()]) : '{0} views, {1}'.trf([v.views, ago(v.at).toLowerCase()])),
                    PersonRow(v.author, trailing: v.author.id == context.session.me?.id ? null : FollowButton(v.author)),
                    if (v.description.isNotEmpty) Text(v.description),
                  ]),
                  if (post != null) Material(color: Colors.white, child: ActionRow(post)),
                  gap8,
                  const AdBox(AdPlace.video),
                  if (v.more.isNotEmpty)
                    Section(title: 'More from {0}'.trf([v.author.name]), children: [
                      for (final m in v.more)
                        InkWell(
                          onTap: () => context.pushReplacement('/video/${m.id}'),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Row(spacing: 12, children: [ClipRRect(borderRadius: BorderRadius.circular(6), child: AppImage(m.thumb, width: 130, height: 76)), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(m.title), Muted(duration(m.seconds))]))]),
                          ),
                        ),
                    ]),
                  const SizedBox(height: 20),
                ]),
              ),
            ]);
          },
        ),
      );
}

class FollowButton extends StatefulWidget {
  const FollowButton(this.user, {super.key});
  final User user;
  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  late bool _on = widget.user.following;
  @override
  Widget build(BuildContext context) => SButton.small((_on ? 'Following' : 'Follow').tr, () async {
        setState(() => _on = !_on);
        if (!await context.attempt(() => context.repos.people.follow(widget.user.id, _on)) && mounted) setState(() => _on = !_on);
      }, kind: _on ? Btn.plain : Btn.outline);
}
