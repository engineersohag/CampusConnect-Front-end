import '../core/config.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/gestures.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/api_client.dart';
import '../data/models.dart';
import '../data/repositories.dart';
import '../state/post_store.dart';
import '../state/session.dart';
import 'app_image.dart';
import 'badges.dart';

extension Ctx on BuildContext {
  Repos get repos => read<Repos>();
  Session get session => read<Session>();
  PostStore get posts => read<PostStore>();
  DataBus get bus => read<DataBus>();

  void toast(String text, {String? action, VoidCallback? onAction}) {
    if (!mounted) return;
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), persist: false, action: action == null ? null : SnackBarAction(label: action, textColor: C.gold, onPressed: onAction!)));
  }

  /// Runs [f]; a failure shows one clear message. Returns true when it worked.
  Future<bool> attempt(Future<void> Function() f) async {
    try {
      await f();
      return true;
    } on ApiException catch (e) {
      toast(e.message.tr);
    } catch (e) {
      debugPrint('$e');
      toast('Something went wrong. Please try again.'.tr);
    }
    return false;
  }

  void back() => canPop() ? pop() : go('/home');
}

enum Btn { primary, outline, plain, quiet, danger, white, ghost }

class SButton extends StatelessWidget {
  const SButton(this.label, this.onTap, {super.key, this.kind = Btn.primary, this.icon, this.leading, this.h = 48, this.size = 16, this.busy = false, this.wide = false, this.color});
  final String label;
  final VoidCallback? onTap;
  final Btn kind;
  final IconData? icon;
  final Widget? leading;
  final double h, size;
  final bool busy, wide;
  final Color? color;

  /// Smaller button used inside cards and rows.
  const SButton.small(this.label, this.onTap, {super.key, this.kind = Btn.outline, this.icon, this.leading, this.busy = false, this.wide = false, this.color})
      : h = 44,
        size = 15;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null && !busy;
    final (bg, fg, side) = off
        ? (C.disabled, C.muted, null)
        : switch (kind) {
            Btn.primary => (C.blueFill, Colors.white, null),
            Btn.outline => (C.card, C.blue, C.blue),
            Btn.plain => (C.card, C.ink, C.border),
            Btn.quiet => (Colors.transparent, C.blue, null),
            Btn.danger => (C.card, C.red, C.red),
            Btn.white => (Colors.white, C.navy, null),
            Btn.ghost => (Colors.transparent, Colors.white, Colors.white),
          };
    final f = color ?? fg;
    final child = Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (busy) ...[SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: f)), const SizedBox(width: 10)] else if (leading != null) ...[leading!, const SizedBox(width: 8)] else if (icon != null) ...[Icon(icon, size: 19, color: f), const SizedBox(width: 8)],
      Flexible(child: Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: f, height: 1.2))),
    ]);
    return Semantics(
      button: true,
      enabled: !off,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(h / 2), side: side == null ? BorderSide.none : BorderSide(color: side, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: h, minWidth: wide ? double.infinity : 0), child: Padding(padding: EdgeInsets.symmetric(horizontal: h > 44 ? 20 : 16, vertical: 4), child: Center(widthFactor: 1, heightFactor: 1, child: child))),
        ),
      ),
    );
  }
}

/// A button that waits for its work, shows a spinner and cannot be pressed twice.
class AsyncButton extends StatefulWidget {
  const AsyncButton(this.label, this.run, {super.key, this.kind = Btn.primary, this.small = false, this.wide = false, this.leading});
  final String label;
  final Future<void> Function()? run;
  final Btn kind;
  final bool small, wide;
  final Widget? leading;
  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool _busy = false;
  Future<void> _go() async {
    if (_busy) return;
    setState(() => _busy = true);
    await context.attempt(widget.run!);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => widget.small
      ? SButton.small(widget.label, widget.run == null ? null : _go, kind: widget.kind, busy: _busy, wide: widget.wide, leading: widget.leading)
      : SButton(widget.label, widget.run == null ? null : _go, kind: widget.kind, busy: _busy, wide: widget.wide, leading: widget.leading);
}

class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, this.label, this.onTap, {super.key, this.color, this.bg, this.size = 24});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color, bg;
  final double size;
  @override
  Widget build(BuildContext context) => IconButton(onPressed: onTap, tooltip: label.tr, icon: Icon(icon, size: size, color: color ?? C.ink), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 44, height: 44), style: IconButton.styleFrom(backgroundColor: bg, tapTargetSize: MaterialTapTargetSize.shrinkWrap));
}

/// White header with a back arrow.
class TopBar extends StatelessWidget implements PreferredSizeWidget {
  const TopBar(this.title, {super.key, this.sub, this.back = true, this.onBack, this.actions = const []});
  final String title;
  final String? sub;
  final bool back;
  final VoidCallback? onBack;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(56);
  @override
  Widget build(BuildContext context) => HeaderBox(
        child: Row(children: [
          if (back) IconBtn(LucideIcons.arrowLeft, 'Back', onBack ?? () => context.back()) else const SizedBox(width: 12),
          const SizedBox(width: 4),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.2))),
              if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: C.muted, height: 1.2)),
            ]),
          ),
          ...actions,
        ]),
      );
}

class HeaderBox extends StatelessWidget implements PreferredSizeWidget {
  const HeaderBox({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 4)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Size get preferredSize => const Size.fromHeight(56);
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: pageBars,
        child: Material(color: C.card, shape: Border(bottom: BorderSide(color: C.line)), child: SafeArea(bottom: false, child: SizedBox(height: 56, child: Padding(padding: padding, child: child)))),
      );
}

/// For pages that start with a cover photo and no bar. When the cover has scrolled away,
/// this puts white behind the clock and icons of the phone, so the page does not run through them.
class StatusShade extends StatefulWidget {
  const StatusShade({super.key, required this.cover, required this.child});

  /// Height of the cover without the status bar.
  final double cover;
  final Widget child;
  @override
  State<StatusShade> createState() => _StatusShadeState();
}

class _StatusShadeState extends State<StatusShade> {
  bool _on = false;

  bool _see(ScrollMetrics m, int depth) {
    if (depth == 0 && m.axis == Axis.vertical && (m.pixels > widget.cover) != _on) setState(() => _on = !_on);
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _see(n.metrics, n.depth),
          child: NotificationListener<ScrollUpdateNotification>(onNotification: (n) => _see(n.metrics, n.depth), child: widget.child),
        ),
        if (_on) Positioned(key: const ValueKey('status bar shade'), top: 0, left: 0, right: 0, height: MediaQuery.paddingOf(context).top, child: ColoredBox(color: C.card)),
      ]);
}

class Section extends StatelessWidget {
  const Section({super.key, this.title, this.trailing, required this.children, this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14)});
  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        child: Padding(
          padding: padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null) Row(children: [Expanded(child: H2(title!)), ?trailing]),
            ...children,
          ]),
        ),
      );
}

class H1 extends StatelessWidget {
  const H1(this.text, {super.key, this.align, this.color, this.size = 28});
  final String text;
  final TextAlign? align;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text, textAlign: align, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.18, letterSpacing: -.2, color: color)));
}

class H2 extends StatelessWidget {
  const H2(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3)));
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 14, this.align, this.lines, this.color});
  final String text;
  final double size;
  final TextAlign? align;
  final int? lines;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, maxLines: lines, overflow: lines == null ? null : TextOverflow.ellipsis, style: TextStyle(fontSize: size, color: color ?? C.muted, height: 1.35));
}

class Bold extends StatelessWidget {
  const Bold(this.text, {super.key, this.size = 16, this.lines, this.color});
  final String text;
  final double size;
  final int? lines;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text, maxLines: lines, overflow: lines == null ? null : TextOverflow.ellipsis, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.3, color: color));
}

class LinkText extends StatelessWidget {
  const LinkText(this.text, this.onTap, {super.key});
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11), child: Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.blue, height: 1.4))));
}

/// Name with the role tag. The name shortens first.
class NameRow extends StatelessWidget {
  const NameRow(this.user, {super.key, this.size = 16, this.tag = true});
  final User user;
  final double size;
  final bool tag;
  @override
  Widget build(BuildContext context) => Row(children: [Flexible(child: Bold(user.name, size: size, lines: 1)), if (tag) ...[const SizedBox(width: 6), RoleTag(user)]]);
}

class PersonRow extends StatelessWidget {
  const PersonRow(this.user, {super.key, this.sub, this.trailing, this.size = 52, this.tag = true, this.onTap, this.link = true});
  final User user;
  final String? sub;
  final Widget? trailing;
  final double size;
  final bool tag, link;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap ?? (link ? () => openProfile(context, user.id) : null),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Avatar(user, size: size),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NameRow(user, tag: tag), Muted(sub ?? user.subtitle, lines: 2)])),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      );
}

void openProfile(BuildContext context, int id) => context.push(id == context.session.me?.id ? '/me' : '/profile/$id');

class MenuLine extends StatelessWidget {
  const MenuLine(this.icon, this.title, this.onTap, {super.key, this.sub, this.color, this.arrow = true});
  final IconData icon;
  final String title;
  final String? sub;
  final VoidCallback onTap;
  final Color? color;
  final bool arrow;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(children: [
            Icon(icon, size: 23, color: color ?? C.ink),
            const SizedBox(width: 14),
            Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: color ?? C.ink, height: 1.3)), if (sub != null) Muted(sub!)])),
            if (arrow) Icon(LucideIcons.chevronRight, size: 19, color: C.muted),
          ]),
        ),
      );
}

class SwitchLine extends StatelessWidget {
  const SwitchLine(this.title, this.value, this.onChanged, {super.key, this.sub, this.bold = false});
  final String title;
  final String? sub;
  final bool value, bold;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(children: [
            Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(fontWeight: bold ? FontWeight.w700 : null, height: 1.35)), if (sub != null) Muted(sub!)])),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged, activeThumbColor: Colors.white, activeTrackColor: C.blueFill, inactiveThumbColor: Colors.white, inactiveTrackColor: const Color(0xFF7A828E), trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent), thumbIcon: const WidgetStatePropertyAll(Icon(Icons.circle, color: Colors.white))),
          ]),
        ),
      );
}

/// Underlined tabs.
class TabsRow extends StatelessWidget {
  const TabsRow(this.items, this.value, this.onChanged, {super.key});
  final Map<String, String> items;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        shape: Border(bottom: BorderSide(color: C.line)),
        child: Row(children: [
          for (final e in items.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: e.key == value,
                child: InkWell(
                  onTap: () => onChanged(e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: e.key == value ? C.blue : Colors.transparent))),
                    child: Text(e.value.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: e.key == value ? C.blue : C.muted)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

class ChipsRow extends StatelessWidget {
  const ChipsRow(this.items, this.value, this.onChanged, {super.key, this.pad = 14});
  final Map<String, String> items;
  final String value;
  final ValueChanged<String> onChanged;
  final double pad;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: pad),
        child: Row(children: [
          for (final e in items.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: e.key == value,
                child: Material(
                  color: e.key == value ? C.tealFill : C.card,
                  shape: StadiumBorder(side: BorderSide(color: e.key == value ? C.teal : C.border, width: 1.5)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(onTap: () => onChanged(e.key), child: Container(constraints: const BoxConstraints(minHeight: 44), alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 15), child: Text(e.value.tr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.2, color: e.key == value ? Colors.white : C.muted)))),
                ),
              ),
            ),
        ]),
      );
}

/// Text input with its label above.
class Field extends StatefulWidget {
  const Field(this.label, this.controller, {super.key, required this.hint, this.help, this.icon, this.lines = 1, this.password = false, this.optional = false, this.type, this.validate, this.maxLength, this.autofill, this.onChanged, this.action, this.enabled = true});
  final String label;
  final TextEditingController controller;
  final String hint;
  final String? help;
  final IconData? icon;
  final int lines;
  final int? maxLength;
  final bool password, optional, enabled;
  final TextInputType? type;
  final String? Function(String)? validate;
  final Iterable<String>? autofill;
  final ValueChanged<String>? onChanged;
  final TextInputAction? action;
  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late bool _hidden = widget.password;
  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FieldLabel(w.label, optional: w.optional),
      const SizedBox(height: 6),
      Semantics(
        label: w.label,
        child: TextFormField(
          controller: w.controller,
          enabled: w.enabled,
          obscureText: _hidden,
          maxLines: w.lines,
          minLines: w.lines,
          keyboardType: w.type ?? (w.lines > 1 ? TextInputType.multiline : null),
          textInputAction: w.action ?? (w.lines > 1 ? TextInputAction.newline : TextInputAction.next),
          autofillHints: w.autofill,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          inputFormatters: [if (w.maxLength != null) LengthLimitingTextInputFormatter(w.maxLength), if (w.type == TextInputType.number) FilteringTextInputFormatter.digitsOnly],
          onChanged: w.onChanged,
          validator: w.validate == null ? null : (v) => w.validate!((v ?? '').trim())?.tr,
          style: const TextStyle(fontSize: 16, height: 1.4),
          decoration: InputDecoration(
            hintText: w.hint,
            prefixIcon: w.icon == null ? null : Icon(w.icon, size: 21, color: C.muted),
            suffixIcon: !w.password ? null : IconButton(tooltip: (_hidden ? 'Show password' : 'Hide password').tr, onPressed: () => setState(() => _hidden = !_hidden), icon: Icon(_hidden ? LucideIcons.eye : LucideIcons.eyeOff, size: 21, color: C.muted)),
          ),
        ),
      ),
      if (w.help != null) Padding(padding: const EdgeInsets.only(top: 6), child: Muted(w.help!, size: 13)),
    ]);
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.optional = false});
  final String text;
  final bool optional;
  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(text: text, children: [if (optional) TextSpan(text: ' (${'optional'.tr})', style: TextStyle(fontWeight: FontWeight.w400, color: C.muted))]), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.4));
}

class Pick extends StatelessWidget {
  const Pick(this.label, this.value, this.options, this.onChanged, {super.key, this.optional = false, this.names, this.error});
  final String label;
  final String? value;
  final List<String> options;
  final Map<String, String>? names;
  final ValueChanged<String?> onChanged;
  final bool optional;
  final String? error;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FieldLabel(label, optional: optional),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: ValueKey('$label$value${options.length}'),
          initialValue: options.contains(value) ? value : null,
          isExpanded: true,
          icon: Icon(LucideIcons.chevronDown, size: 20, color: C.muted),
          hint: Text('Choose'.tr, style: TextStyle(color: C.muted, fontFamily: 'AnekBangla')),
          style: TextStyle(fontFamily: 'AnekBangla', fontSize: 16, color: C.ink, height: 1.4),
          dropdownColor: C.card,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          validator: (v) => optional || v != null ? null : 'Choose one'.tr,
          items: [for (final o in options) DropdownMenuItem(value: o, child: Text(names?[o] ?? digits(o.tr), maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: onChanged,
        ),
      ]);
}

/// Big choice row with an icon, used for privacy and topics.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile(this.icon, this.title, this.sub, this.selected, this.onTap, {super.key});
  final IconData icon;
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? C.tint : C.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: selected ? C.blue : C.border, width: selected ? 2 : 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Row(children: [Icon(icon, size: 23, color: selected ? C.blue : C.muted), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bold(title), if (sub.isNotEmpty) Muted(sub)]))])),
          ),
        ),
      );
}

class SearchBox extends StatefulWidget {
  const SearchBox(this.hint, this.onChanged, {super.key, this.autofocus = false, this.controller, this.onSubmit});
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmit;
  final bool autofocus;
  final TextEditingController? controller;
  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  Timer? _wait;
  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
        onSubmitted: widget.onSubmit,
        onChanged: (v) {
          _wait?.cancel();
          _wait = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v.trim()));
        },
        style: const TextStyle(fontSize: 16, height: 1.3),
        decoration: InputDecoration(hintText: widget.hint, filled: true, fillColor: C.tint, contentPadding: const EdgeInsets.symmetric(vertical: 11), prefixIcon: Icon(LucideIcons.search, size: 19, color: C.muted), prefixIconConstraints: const BoxConstraints(minWidth: 42), border: _b, enabledBorder: _b, focusedBorder: _b),
      );
  static final _b = OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none);
}

/// Coloured message box.
class Note extends StatelessWidget {
  const Note(this.icon, this.text, {super.key, this.bg, this.fg, this.iconColor});
  final IconData icon;
  final String text;
  final Color? bg, fg, iconColor;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: bg ?? C.pick(0xFFEFEFEC, 0xFF262C34), borderRadius: BorderRadius.circular(8)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 23, color: iconColor ?? fg ?? C.ink), const SizedBox(width: 12), Expanded(child: Text(text, style: TextStyle(fontSize: 15, height: 1.4, color: fg ?? C.ink)))]));
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, {super.key, this.sub, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? sub, action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 44),
        child: Column(children: [
          const SizedBox(width: double.infinity),
          Container(width: 72, height: 72, decoration: BoxDecoration(color: C.tint, shape: BoxShape.circle), child: Icon(icon, size: 32, color: C.blue)),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3)),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: Muted(sub!, size: 15, align: TextAlign.center)),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 14), child: SButton.small(action!, onAction)),
        ]),
      );
}

class Busy extends StatelessWidget {
  const Busy({super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.all(36), child: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: C.blue))));
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry(this.error, this.retry, {super.key});
  final Object error;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) {
    final e = error;
    return EmptyState(e is ApiException && e.offline ? LucideIcons.wifiOff : LucideIcons.circleAlert, (e is ApiException ? e.message : 'Something went wrong. Please try again.').tr, action: 'Try again'.tr, onAction: retry);
  }
}

final _url = RegExp(r'https?://[^\s<>"]*[^\s<>".,;:!?\)\]।]');

/// The first web address in [text].
String? firstLink(String text) => _url.firstMatch(text)?[0];

/// Links to Sutro itself open inside the app, others in the browser.
void openLink(BuildContext context, String url) {
  final u = Uri.tryParse(url);
  if (u == null) return;
  if (u.host == Uri.parse(AppConfig.shareBaseUrl).host && RegExp(r'^/(post|group|community|profile|video)/\d+$').hasMatch(u.path)) {
    context.push(u.path);
  } else {
    context.attempt(() => launchUrl(u, mode: LaunchMode.externalApplication));
  }
}

/// Text in which web addresses can be tapped.
class LinkedText extends StatefulWidget {
  const LinkedText(this.text, {super.key, this.style, this.maxLines, this.select = false});
  final String text;
  final TextStyle? style;
  final int? maxLines;

  /// Lets people mark and copy a part of it.
  final bool select;
  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  final _taps = <TapGestureRecognizer>[];
  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.text, parts = <InlineSpan>[];
    _clear();
    var at = 0;
    for (final m in _url.allMatches(t)) {
      if (m.start > at) parts.add(TextSpan(text: t.substring(at, m.start)));
      final tap = TapGestureRecognizer()..onTap = () => openLink(context, m[0]!);
      _taps.add(tap);
      parts.add(TextSpan(text: m[0], style: TextStyle(color: C.blue, fontWeight: FontWeight.w600), recognizer: tap));
      at = m.end;
    }
    if (parts.isEmpty) return widget.select ? SelectableText(t, style: widget.style) : Text(t, style: widget.style, maxLines: widget.maxLines, overflow: widget.maxLines == null ? null : TextOverflow.ellipsis);
    if (at < t.length) parts.add(TextSpan(text: t.substring(at)));
    final span = TextSpan(children: parts);
    return widget.select ? SelectableText.rich(span, style: widget.style) : Text.rich(span, style: widget.style, maxLines: widget.maxLines, overflow: widget.maxLines == null ? null : TextOverflow.ellipsis);
  }
}

/// Grey shapes of two posts, shown while the first posts load.
class PostsLoading extends StatefulWidget {
  const PostsLoading({super.key});
  @override
  State<PostsLoading> createState() => _PostsLoadingState();
}

class _PostsLoadingState extends State<PostsLoading> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who turned animations off on the phone see it stand still.
    MediaQuery.disableAnimationsOf(context) ? _c.value = 0 : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = C.pick(0xFFE4E6E9, 0xFF2A313A);
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)));
    return Semantics(
      label: 'Loading'.tr,
      child: Column(children: [
        for (var i = 0; i < 2; i++)
          Container(
            color: C.card,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(16),
            child: FadeTransition(
              opacity: Tween(begin: 1.0, end: .5).animate(_c),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                Row(spacing: 12, children: [Container(width: 50, height: 50, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [bar(150, 14), bar(95, 11)])]),
                bar(double.infinity, 13),
                bar(210, 13),
                bar(double.infinity, 150),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Loads something, shows waiting, error and result, and loads again when one of [topics] changes.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.topics = const [], this.waiting});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  final List<String> topics;
  final Widget? waiting;
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _has = false;
  int _run = 0;
  late final DataBus _bus = context.bus;
  late int _seen;
  int _sum() => widget.topics.fold(0, (a, t) => a + _bus.version(t));

  @override
  void initState() {
    super.initState();
    _seen = _sum(); // Read now: a lazy value would already hold the first change.
    _bus.addListener(_changed);
    _load();
  }

  void _changed() {
    if (_sum() != _seen) {
      _seen = _sum();
      _load();
    }
  }

  @override
  void dispose() {
    _bus.removeListener(_changed);
    super.dispose();
  }

  Future<void> _load() async {
    final run = ++_run;
    if (_error != null) setState(() => _error = null);
    try {
      final d = await widget.load();
      if (mounted && run == _run) setState(() { _data = d; _has = true; });
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_has) return widget.builder(context, _data as T, _load);
    if (_error != null) return SingleChildScrollView(child: ErrorRetry(_error!, _load));
    return widget.waiting ?? const Busy();
  }
}

/// White panel from the bottom.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x8C0A1422),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86, maxWidth: 640),
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: C.pick(0xFFC4C7CC, 0xFF4A525E), borderRadius: BorderRadius.circular(2)))), builder(c)]),
        ),
      ),
    );

/// Asks before something that cannot be undone.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes}) async =>
    await showSheet<bool>(
      context,
      (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Muted(body, size: 16),
        const SizedBox(height: 18),
        SButton(yes, () => Navigator.pop(c, true), kind: Btn.danger),
        const SizedBox(height: 8),
        SButton('Cancel'.tr, () => Navigator.pop(c, false), kind: Btn.quiet),
      ]),
    ) ??
    false;

/// Bar at the bottom for the main button of a form.
class Footer extends StatelessWidget {
  const Footer({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        shape: Border(top: BorderSide(color: C.line)),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: children))),
      );
}

/// White scrolling page with the standard spacing. [fill] pushes a Spacer page to full height.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.children, this.gap = 16, this.fill = false, this.center = false});
  final List<Widget> children;
  final double gap;
  final bool fill, center;
  @override
  Widget build(BuildContext context) {
    final col = Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch, spacing: gap, children: children);
    if (!fill) return SingleChildScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), child: col);
    return LayoutBuilder(builder: (_, b) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), child: ConstrainedBox(constraints: BoxConstraints(minHeight: (b.maxHeight - 44).clamp(0, double.infinity)), child: IntrinsicHeight(child: col))));
  }
}

const gap8 = SizedBox(height: 8);

String? required_(String v) => v.isEmpty ? 'This is needed' : null;
String? emailRule(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v) ? null : 'Write a full email address';
String? rollRule(String v) => RegExp(r'^\d{6}$').hasMatch(v) ? null : 'A board roll has 6 digits';
String? rollOptional(String v) => v.isEmpty ? null : rollRule(v);
String? passwordRule(String v) => v.length >= 8 ? null : 'Use at least 8 characters';
