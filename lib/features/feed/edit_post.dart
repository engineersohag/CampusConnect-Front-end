import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import 'event_parts.dart';
import 'post_card.dart';

void openEditPost(BuildContext context, Post post) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => EditPostScreen(post)));

/// Changes the words of my own post. Photos and polls stay as they are.
class EditPostScreen extends StatefulWidget {
  const EditPostScreen(this.post, {super.key});
  final Post post;
  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final _text = TextEditingController(text: widget.post.text), _title = TextEditingController(text: widget.post.title), _place = TextEditingController(text: widget.post.event?.place);
  late DateTime? _at = widget.post.event?.at;
  bool get _titled => widget.post.kind != 'normal';
  bool get _changed => _text.text != widget.post.text || _title.text != widget.post.title || _at != widget.post.event?.at || _place.text != (widget.post.event?.place ?? '');

  @override
  void dispose() {
    _text.dispose();
    _title.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_changed && !await confirm(context, title: 'Leave without saving?'.tr, body: 'Your changes will be lost.'.tr, yes: 'Leave'.tr)) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_titled && (_title.text.trim().isEmpty || _text.text.trim().isEmpty)) return context.toast('Write a title and the details.'.tr);
    final p = await context.posts.edit(widget.post.id, _text.text.trim(), title: _titled ? _title.text.trim() : null, eventAt: _at, eventPlace: widget.post.event == null ? null : _place.text.trim());
    if (!mounted) return;
    context.toast((p.waiting && !widget.post.waiting ? 'Sent. A group admin checks it first.' : 'Post saved after your changes').tr);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (!did) _close();
        },
        child: Scaffold(
          appBar: TopBar('Edit post'.tr, onBack: _close, actions: [AsyncButton('Save'.tr, _save, small: true, kind: Btn.primary), const SizedBox(width: 8)]),
          body: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.all(16), children: [
            if (_titled) Padding(padding: const EdgeInsets.only(bottom: 14), child: Field('Title'.tr, _title, hint: 'For example: Lab closed on Sunday'.tr, maxLength: 160)),
            if (widget.post.event != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: EventFields(at: _at, place: _place, onPick: (d) => setState(() => _at = d))),
            TextField(controller: _text, autofocus: true, minLines: 5, maxLines: null, maxLength: 5000, textCapitalization: TextCapitalization.sentences, style: const TextStyle(fontSize: 19, height: 1.45), decoration: InputDecoration(hintText: 'What do you want to share?'.tr, hintStyle: TextStyle(fontSize: 19, color: C.muted), counterText: '', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero)),
            const SizedBox(height: 14),
            if (widget.post.media.isNotEmpty) IgnorePointer(child: PostMedia(widget.post)),
          ]),
        ),
      );
}
