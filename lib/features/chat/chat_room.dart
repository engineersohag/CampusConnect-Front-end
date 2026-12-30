import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/sample/sample_seed.dart' show pic;
import '../../state/video_upload.dart';
import '../../widgets/app_image.dart';
import '../../widgets/badges.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../feed/post_card.dart';
import '../feed/post_screen.dart' show RoundInput;
import '../groups/group_screens.dart' show PeopleChooser, membersText, roleText;
import 'chat_list.dart';

/// A message that is still on its way, or did not go.
class _Outgoing {
  _Outgoing(this.send, {this.text = '', this.label = ''});
  final Future<Message> Function() send;
  final String text, label;
  bool failed = false;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.id, {super.key});
  final int id;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _text = TextEditingController(), _scroll = ScrollController(), _focus = FocusNode();
  final _messages = <Message>[], _out = <_Outgoing>[];
  Chat? _chat;
  Object? _error;
  Timer? _poll;
  bool _older = true, _loadingOlder = false, _polling = false;
  late final _bus = context.bus;
  late final _session = context.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 200) _loadOlder();
    });
    _seenBus = _bus.version('chat${widget.id}');
    _bus.addListener(_onBus);
    _load();
  }

  late int _seenBus;
  int _seenId = 0;
  int? _now;
  Message? _replyTo;
  void _onBus() {
    final v = _bus.version('chat${widget.id}');
    if (v != _seenBus) {
      _seenBus = v;
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bus.removeListener(_onBus);
    _poll?.cancel();
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    scheduleMicrotask(() {
      _bus.bump('chats');
      _session.refreshCounts();
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => s == AppLifecycleState.resumed ? _startPolling() : _poll?.cancel();

  void _startPolling() {
    _poll?.cancel();
    if (_chat != null) _poll = Timer.periodic(const Duration(seconds: AppConfig.chatPollSeconds), (_) => _fetchNew());
  }

  Future<void> _load() async {
    final r = context.repos.chats;
    setState(() => _error = null);
    try {
      final c = await r.one(widget.id);
      final n = await r.news(widget.id);
      if (!mounted) return;
      setState(() { _chat = c; _messages..clear()..addAll(n.messages); _older = true; _seenId = n.seenId; _now = n.now; });
      unawaited(r.read(widget.id).catchError((_) {}));
      _startPolling();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Live updates by asking for newer messages. A Laravel Reverb socket can call this same method.
  Future<void> _fetchNew() async {
    if (_polling) return;
    _polling = true;
    final r = context.repos.chats;
    try {
      final n = await r.news(widget.id, afterId: _messages.lastOrNull?.id, since: _now), m = n.messages;
      _now = n.now ?? _now;
      if (mounted && n.seenId != _seenId) setState(() => _seenId = n.seenId);
      if (mounted && n.changed.isNotEmpty) setState(() => n.changed.forEach(_swap));
      if (mounted && m.isNotEmpty) {
        setState(() => _addNew(m));
        unawaited(r.read(widget.id).catchError((_) {}));
      }
    } catch (_) {
      // Tries again on the next round.
    } finally {
      _polling = false;
    }
  }

  /// Puts the newest copy of a message in the place of the old one.
  void _swap(Message m) {
    final i = _messages.indexWhere((x) => x.id == m.id);
    if (i >= 0) _messages[i] = m;
    if (m.unsent && _replyTo?.id == m.id) _replyTo = null;
  }

  Future<void> _change(Future<Message> Function() f) => context.attempt(() async {
        final m = await f();
        if (mounted) setState(() => _swap(m));
      });

  void _answer(Message m) {
    if (m.unsent) return;
    HapticFeedback.selectionClick();
    setState(() => _replyTo = m);
    _focus.requestFocus();
  }

  void _options(Message m) {
    if (m.unsent) return;
    HapticFeedback.selectionClick();
    final r = context.repos.chats, mine = m.sender.id == _session.me?.id;
    showSheet<void>(
      context,
      (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ReactionPicker(selected: m.myReaction, onPick: (k) { Navigator.pop(c); _change(() => r.react(widget.id, m.id, k)); }),
        gap8,
        MenuLine(LucideIcons.reply, 'Reply'.tr, () { Navigator.pop(c); _answer(m); }, arrow: false),
        if (m.type == 'text')
          MenuLine(LucideIcons.copy, 'Copy text'.tr, () {
            Navigator.pop(c);
            Clipboard.setData(ClipboardData(text: m.text));
            context.toast('Message copied'.tr);
          }, arrow: false),
        if (mine)
          MenuLine(LucideIcons.undo2, 'Take back message'.tr, () async {
            Navigator.pop(c);
            if (!await confirm(context, title: 'Take back this message?'.tr, body: 'Nobody in this chat can read it any more. They see that a message was taken back.'.tr, yes: 'Take back message'.tr) || !mounted) return;
            await _change(() => r.unsend(widget.id, m.id));
          }, color: C.red, arrow: false),
      ]),
    );
  }

  void _addNew(List<Message> l) {
    for (final m in l) {
      if (!_messages.any((x) => x.id == m.id)) _messages.add(m);
    }
  }

  Future<void> _loadOlder() async {
    if (!_older || _loadingOlder || _messages.isEmpty) return;
    _loadingOlder = true;
    try {
      final (m, _) = await context.repos.chats.messages(widget.id, beforeId: _messages.first.id);
      if (mounted) setState(() { _messages.insertAll(0, m); _older = m.isNotEmpty; });
    } catch (_) {
    } finally {
      _loadingOlder = false;
    }
  }

  void _send(_Outgoing o) {
    setState(() { o.failed = false; if (!_out.contains(o)) _out.add(o); });
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    o.send().then((m) {
      if (mounted) setState(() { _out.remove(o); _addNew([m]); });
    }).catchError((Object e) {
      if (!mounted) return;
      setState(() => o.failed = true);
      context.toast((e is ApiException ? e.message : 'Something went wrong. Please try again.').tr);
    });
  }

  /// The message this new one answers. It is used once.
  int? _takeReply() {
    final id = _replyTo?.id;
    if (id != null) setState(() => _replyTo = null);
    return id;
  }

  void _sendText() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    final r = context.repos.chats;
    _text.clear();
    final to = _takeReply();
    _send(_Outgoing(() => r.send(widget.id, text: t, replyTo: to), text: t));
  }

  Future<void> _attach() async {
    final mb = context.session.maxVideoMb;
    final kind = await showSheet<String>(context, (c) => Column(children: [MenuLine(LucideIcons.image, 'Photo'.tr, () => Navigator.pop(c, 'photo'), arrow: false), MenuLine(LucideIcons.video, 'Video, up to {0}'.trf([sizeLimit(mb)]), () => Navigator.pop(c, 'video'), arrow: false)]));
    if (kind == null || !mounted) return;
    final f = kind == 'photo' ? await pickPhoto(context) : await pickVideo(context);
    if (f == null || !mounted) return;
    final r = context.repos, to = _takeReply();
    if (kind == 'photo') return _send(_Outgoing(() async => r.chats.send(widget.id, type: 'image', mediaId: (await r.media.send(f, 'image')).id, replyTo: to), label: 'Photo'));
    final up = VideoUpload(r.media, maxBytes: mb * 1024 * 1024);
    _send(_Outgoing(() async {
      up.file == null ? await up.choose(f) : await up.resume();
      if (up.stage == UploadStage.tooBig) throw ApiException('This video is over the {0} limit.'.trf([sizeLimit(mb)]), status: 422);
      if (up.stage != UploadStage.ready) throw ApiException('The upload stopped. Try again.', status: 500);
      return r.chats.send(widget.id, type: 'video', mediaId: (await up.finish(title: '', description: '')).id, replyTo: to);
    }, label: 'Video'));
  }

  void _sendVoice(XFile f, int seconds) {
    final r = context.repos, to = _takeReply();
    _send(_Outgoing(() async => r.chats.send(widget.id, type: 'audio', replyTo: to, mediaId: (await r.media.send(f, 'audio')).id, duration: seconds), label: 'Voice message'));
  }

  @override
  Widget build(BuildContext context) {
    final c = _chat, me = _session.me?.id;
    final lastMine = _messages.lastIndexWhere((m) => m.sender.id == me);
    return Scaffold(
      backgroundColor: C.grey,
      appBar: HeaderBox(
        child: Row(children: [
          IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back()),
          if (c != null) ...[
            Expanded(
              child: InkWell(
                onTap: () => context.push('/chat/${c.id}/info'),
                child: Row(spacing: 8, children: [
                  ChatFace(c, size: 44),
                  Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(c.title, size: 17, lines: 1), Muted(c.isGroup ? [membersText(c.members), if (c.active > 0) '{0} active'.trf([c.active])].join(', ') : (c.people.firstOrNull?.online ?? false) ? 'Active now'.tr : c.people.firstOrNull?.subtitle ?? '', lines: 1)])),
                ]),
              ),
            ),
            IconBtn(LucideIcons.info, 'Chat details', () => context.push('/chat/${c.id}/info'), color: C.blue),
          ],
        ]),
      ),
      body: c == null
          ? _error == null ? const Busy() : ErrorRetry(_error!, _load)
          : Column(children: [
              Expanded(
                child: _messages.isEmpty && _out.isEmpty
                    ? Center(child: SingleChildScrollView(child: EmptyState(LucideIcons.messageCircle, 'Say hello to {0}'.trf([c.isGroup ? c.title : c.people.first.firstName]))))
                    : ListView.builder(
                        controller: _scroll,
                        reverse: true,
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        itemCount: _messages.length + _out.length,
                        itemBuilder: (_, k) {
                          if (k < _out.length) return _outgoing(_out[_out.length - 1 - k]);
                          final i = _messages.length - 1 - (k - _out.length), m = _messages[i], mine = m.sender.id == me;
                          final gap = i == 0 || m.at.difference(_messages[i - 1].at).inMinutes > 60;
                          final first = i == 0 || gap || _messages[i - 1].sender.id != m.sender.id;
                          return Column(key: ValueKey(m.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (gap) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Muted(dayLabel(m.at), size: 13, align: TextAlign.center)),
                            Dismissible(
                              key: ValueKey('swipe${m.id}'),
                              direction: m.unsent ? DismissDirection.none : DismissDirection.startToEnd,
                              dismissThresholds: const {DismissDirection.startToEnd: .2},
                              confirmDismiss: (_) async { _answer(m); return false; },
                              background: Align(alignment: Alignment.centerLeft, child: Icon(LucideIcons.reply, size: 22, color: C.blue)),
                              child: GestureDetector(onLongPress: () => _options(m), child: _Bubble(m, mine: mine, showName: c.isGroup && !mine && first, group: c.isGroup, onFaces: () => _options(m))),
                            ),
                            if (i == lastMine && _out.isEmpty && !c.isGroup) Padding(padding: const EdgeInsets.only(bottom: 4), child: Muted((m.seen || m.id <= _seenId || i < _messages.length - 1 ? 'Seen' : 'Sent').tr, size: 13, align: TextAlign.right)),
                          ]);
                        },
                      ),
              ),
              if (_replyTo != null)
                Container(
                  decoration: BoxDecoration(color: C.card, border: Border(top: BorderSide(color: C.line))),
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                  child: Row(spacing: 10, children: [
                    Icon(LucideIcons.reply, size: 20, color: C.blue),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold('Replying to {0}'.trf([_replyTo!.sender.id == me ? 'yourself'.tr : _replyTo!.sender.name]), size: 14, lines: 1), Muted(quoteText(_replyTo!.type, _replyTo!.text), lines: 1)])),
                    IconBtn(LucideIcons.x, 'Cancel', () => setState(() => _replyTo = null), size: 20, color: C.muted),
                  ]),
                ),
              _Bar(text: _text, focus: _focus, onSend: _sendText, onAttach: _attach, onVoice: _sendVoice),
            ]),
    );
  }

  Widget _outgoing(_Outgoing o) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Opacity(opacity: .7, child: _TextBubble(o.text.isEmpty ? o.label.tr : o.text, true)),
          o.failed ? LinkText('Not sent. Tap to try again'.tr, () => _send(o)) : Muted('Sending'.tr, size: 13),
        ]),
      );
}

/// What stands for a message in a quote.
String quoteText(String type, String text) => switch (type) { 'image' => 'Photo'.tr, 'video' => 'Video'.tr, 'audio' => 'Voice message'.tr, _ => text };

class _TextBubble extends StatelessWidget {
  const _TextBubble(this.text, this.mine);
  final String text;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(18), s = Radius.circular(4);
    final style = TextStyle(color: mine ? Colors.white : C.ink, height: 1.4);
    final link = firstLink(text);
    return Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .74),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(color: mine ? C.blueFill : C.card, borderRadius: BorderRadius.only(topLeft: r, topRight: r, bottomLeft: mine ? r : s, bottomRight: mine ? s : r)),
      child: link == null
          ? Text(text, style: style)
          : InkWell(
              onTap: () => openLink(context, link),
              child: Text(text, style: style.copyWith(decoration: TextDecoration.underline, decorationColor: style.color)),
            ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m, {required this.mine, required this.showName, required this.group, required this.onFaces});
  final VoidCallback onFaces;
  final Message m;
  final bool mine, showName, group;

  Widget _quote(Quote q) => Container(
        constraints: const BoxConstraints(maxWidth: 260),
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
        decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(10), border: Border(left: BorderSide(color: C.blue, width: 3))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(q.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: C.navyInk)), Muted(quoteText(q.type, q.text), size: 13, lines: 2)]),
      );

  Widget _faces() => Semantics(
        button: true,
        label: 'Reactions'.tr,
        child: InkWell(
          onTap: onFaces,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: m.myReaction == null ? C.line : C.blue)),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              for (final (type, _) in m.reactions) if (reactionOf(type) case final r?) Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, color: r.color), child: Icon(r.icon, size: 10, color: Colors.white)),
              if (m.reactions.fold(0, (a, r) => a + r.$2) case final n when n > 1) Muted(num_(n), size: 13),
            ]),
          ),
        ),
      );

  /// The message, with what it answers on top and the reactions under it.
  Widget _content(BuildContext context) => m.replyTo == null && m.reactions.isEmpty
      ? _body(context)
      : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [if (m.replyTo != null) _quote(m.replyTo!), _body(context), if (m.reactions.isNotEmpty) _faces()]);

  Widget _body(BuildContext context) {
    if (m.unsent) return Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.border)), child: Text('This message was taken back'.tr, style: TextStyle(fontSize: 15, height: 1.35, fontStyle: FontStyle.italic, color: C.muted)));
    Widget media(Widget child) => ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 240, child: child));
    return switch (m.type) {
      'image' => InkWell(onTap: () => openPhotos(context, [m.url], 0), child: media(AppImage(m.url, height: 150, label: 'Photo'.tr))),
      'video' => media(VideoThumb(thumb: m.thumb, seconds: m.seconds, height: 140, disc: 50, onTap: () => context.push('/video/${m.videoId}'))),
      'audio' => VoiceBubble(m, mine: mine),
      _ => _TextBubble(m.text, mine),
    };
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: mine
            ? Align(alignment: Alignment.centerRight, child: _content(context))
            : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (group) Padding(padding: const EdgeInsets.only(right: 8), child: InkWell(onTap: () => openProfile(context, m.sender.id), child: Avatar(m.sender, size: 34))),
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                    if (showName) Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(m.sender.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w600))), const SizedBox(width: 6), RoleTag(m.sender)]),
                    _content(context),
                  ]),
                ),
              ]),
      );
}

/// Plays a voice message. Sample messages have no sound file, so only their timer runs.
class VoiceBubble extends StatefulWidget {
  const VoiceBubble(this.message, {super.key, required this.mine});
  final Message message;
  final bool mine;
  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  AudioPlayer? _player;
  Timer? _clock;
  bool _on = false;
  double _at = 0;

  @override
  void dispose() {
    _clock?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final url = widget.message.url;
    if (url.isEmpty) {
      setState(() => _on = !_on);
      _clock?.cancel();
      if (_on) _clock = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() { _at += .25; if (_at >= widget.message.seconds) { _at = 0; _on = false; _clock!.cancel(); } }));
      return;
    }
    if (_player == null) {
      final p = _player = AudioPlayer();
      p.onPositionChanged.listen((d) { if (mounted) setState(() => _at = d.inMilliseconds / 1000); });
      p.onPlayerComplete.listen((_) { if (mounted) setState(() { _on = false; _at = 0; }); });
    }
    await context.attempt(() async {
      if (_on) {
        await _player!.pause();
      } else {
        await _player!.play(url.startsWith('file:') && !kIsWeb ? DeviceFileSource(url.substring(5)) : UrlSource(url));
      }
      if (mounted) setState(() => _on = !_on);
    });
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.mine ? Colors.white : C.blue, total = widget.message.seconds, done = total == 0 ? 0.0 : _at / total;
    const bars = [8.0, 16, 24, 12, 28, 18, 10, 22, 14, 26, 12, 8];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
      decoration: BoxDecoration(color: widget.mine ? C.blueFill : C.card, borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
        IconBtn(_on ? Icons.pause_rounded : Icons.play_arrow_rounded, 'Play voice message', _toggle, color: widget.mine ? C.blueFill : C.card, bg: fg),
        Row(spacing: 3, children: [for (final (i, h) in bars.indexed) Container(width: 3, height: h.toDouble(), decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: _at > 0 && i / bars.length > done ? fg.withValues(alpha: .4) : fg))]),
        Text(duration(_at > 0 ? _at.floor() : total), style: TextStyle(fontSize: 14, color: widget.mine ? Colors.white : C.ink)),
      ]),
    );
  }
}

class _Bar extends StatefulWidget {
  const _Bar({required this.focus, required this.text, required this.onSend, required this.onAttach, required this.onVoice});
  final FocusNode focus;
  final TextEditingController text;
  final VoidCallback onSend, onAttach;
  final void Function(XFile, int seconds) onVoice;
  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  AudioRecorder? _rec;
  Timer? _clock;
  int? _seconds;

  @override
  void dispose() {
    _clock?.cancel();
    _rec?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final rec = _rec ??= AudioRecorder();
    if (!await rec.hasPermission()) {
      if (mounted) context.toast('Sutro needs permission to use your microphone. Allow it in phone settings.'.tr);
      return;
    }
    final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await rec.start(const RecordConfig(bitRate: 64000), path: path);
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _seconds = 0);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _seconds = _seconds! + 1);
      if (_seconds! >= 300) _stop(true); // five minutes at most
    });
  }

  Future<void> _stop(bool send) async {
    _clock?.cancel();
    final n = _seconds ?? 0;
    setState(() => _seconds = null);
    final path = await _rec?.stop();
    if (send && path != null && n > 0) widget.onVoice(XFile(path, name: 'voice.m4a'), n);
  }

  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        shape: Border(top: BorderSide(color: C.line)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: _seconds != null
                ? Row(children: [
                    IconBtn(LucideIcons.trash2, 'Delete recording', () => _stop(false), color: C.red),
                    const SizedBox(width: 8),
                    Icon(Icons.fiber_manual_record, size: 16, color: C.red),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${'Recording'.tr} ${duration(_seconds!)}', style: const TextStyle(fontWeight: FontWeight.w600))),
                    IconBtn(LucideIcons.sendHorizontal, 'Send', () => _stop(true), color: C.blue),
                  ])
                : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    IconBtn(LucideIcons.image, 'Send a photo or video', widget.onAttach, color: C.blue),
                    IconBtn(LucideIcons.mic, 'Record a voice message', () => context.attempt(_start), color: C.blue),
                    Expanded(child: RoundInput(widget.text, 'Message'.tr, filled: true, focus: widget.focus)),
                    IconBtn(LucideIcons.sendHorizontal, 'Send', widget.onSend, color: C.blue),
                  ]),
          ),
        ),
      );
}

class ChatInfoScreen extends StatelessWidget {
  const ChatInfoScreen(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context) {
    final topic = 'chat$id';
    return Scaffold(
      backgroundColor: C.grey,
      appBar: TopBar('Chat details'.tr),
      body: Loader<(Chat, List<Media>, List<GroupMember>)>(
        load: () async {
          final r = context.repos.chats;
          return (await r.one(id), await r.media(id), await r.members(id));
        },
        topics: [topic],
        builder: (context, d, reload) {
          final (c, media, people) = d;
          final r = context.repos.chats, bus = context.bus, other = c.isGroup ? null : c.people.first;
          return ListView(children: [
            Section(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20), children: [
              Center(child: ChatFace(c, size: 96)),
              gap8,
              Text(c.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25)),
              Muted(c.isGroup ? membersText(c.members) : other!.subtitle, size: 15, align: TextAlign.center),
            ]),
            gap8,
            Section(children: [
              SwitchLine('Mute notifications'.tr, c.muted, (v) => context.attempt(() async { await r.mute(id, v); await reload(); }), bold: true),
              if (c.isGroup) MenuLine(LucideIcons.userPlus, 'Add people'.tr, () => showSheet<void>(context, (_) => PeopleChooser(title: 'Add people'.tr, button: 'Add to chat'.tr, skip: {for (final p in people) p.user.id}, onDone: (ids) async { await r.addPeople(id, ids); bus.bump(topic); }))),
              if (c.groupId != null) MenuLine(LucideIcons.messagesSquare, 'Open group page'.tr, () => context.push('/group/${c.groupId}')),
              if (other != null) MenuLine(LucideIcons.userRound, 'See profile'.tr, () => openProfile(context, other.id)),
            ]),
            gap8,
            if (media.isNotEmpty) ...[
              Section(title: 'Photos and videos'.tr, children: [
                const SizedBox(height: 10),
                GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4, childAspectRatio: 1.3, children: [
                  for (final m in media)
                    InkWell(
                      onTap: () => m.isVideo ? context.push('/video/${m.id}') : openPhotos(context, [m.url], 0),
                      child: Stack(fit: StackFit.expand, children: [AppImage(m.isVideo ? m.thumb ?? (AppConfig.useSample ? pic('lab') : null) : m.url), if (m.isVideo) const Center(child: PlayDisc(size: 34))]),
                    ),
                ]),
              ]),
              gap8,
            ],
            if (c.isGroup) ...[
              Section(title: 'Members'.tr, children: [for (final p in people) PersonRow(p.user, sub: roleText(p))]),
              gap8,
              Section(children: [
                MenuLine(LucideIcons.logOut, 'Leave chat'.tr, () async {
                  if (!await confirm(context, title: 'Leave this chat?'.tr, body: 'You will not get new messages from it.'.tr, yes: 'Leave chat'.tr) || !context.mounted) return;
                  if (await context.attempt(() => r.leave(id)) && context.mounted) { bus.bump('chats'); context.go('/home'); context.push('/chats'); }
                }, color: C.red),
              ]),
            ],
            const SizedBox(height: 16),
          ]);
        },
      ),
    );
  }
}
