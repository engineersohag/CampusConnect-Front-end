import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/photo_pick.dart';
import '../feed/post_card.dart' show openPhotos;

/// Cover on top of a group or community page. The people who run it get a camera button.
class PlaceCover extends StatelessWidget {
  const PlaceCover({super.key, required this.cover, required this.height, required this.onSave, this.manages = false, this.trailing});
  final String? cover;
  final double height;
  final bool manages;
  final Widget? trailing;

  /// Gets the id of the new photo, or null to remove the cover.
  final Future<void> Function(int? mediaId) onSave;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + top,
      child: Stack(fit: StackFit.expand, children: [
        cover == null ? Container(decoration: const BoxDecoration(gradient: C.night)) : InkWell(onTap: () => openPhotos(context, [cover!], 0), child: AppImage(cover, label: 'Cover photo'.tr)),
        Positioned(left: 8, top: top + 6, child: IconBtn(LucideIcons.arrowLeft, 'Back', () => context.back(), color: Colors.white, bg: C.scrim)),
        if (trailing != null) Positioned(right: 8, top: top + 6, child: trailing!),
        if (manages) Positioned(right: 8, bottom: 8, child: CoverButton(hasCover: cover != null, onSave: onSave)),
      ]),
    );
  }
}

class CoverButton extends StatefulWidget {
  const CoverButton({super.key, required this.hasCover, required this.onSave});
  final bool hasCover;
  final Future<void> Function(int? mediaId) onSave;
  @override
  State<CoverButton> createState() => _CoverButtonState();
}

class _CoverButtonState extends State<CoverButton> {
  bool _busy = false;

  Future<void> _save(Future<int?> Function() id, String done) async {
    setState(() => _busy = true);
    if (await context.attempt(() async => widget.onSave(await id())) && mounted) context.toast(done.tr);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pick() async {
    final f = await pickPhoto(context, remove: widget.hasCover ? () => _save(() async => null, 'Cover photo removed') : null);
    if (f == null || !mounted) return;
    final media = context.repos.media;
    await _save(() async => (await media.send(f, 'image')).id, 'Cover photo changed');
  }

  @override
  Widget build(BuildContext context) => Material(
        color: C.scrim,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          label: 'Change cover photo'.tr,
          excludeSemantics: true,
          child: InkWell(
            onTap: _busy ? null : _pick,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Icon(LucideIcons.camera, size: 20, color: Colors.white),
                Text((widget.hasCover ? 'Edit cover' : 'Add cover').tr, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.2, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
}

/// Name and description of a group. A community keeps its name, because an admin approved it.
void editPlace(BuildContext context, {String? name, required String about, bool aboutNeeded = false, required Future<void> Function(Json) save}) => showSheet<void>(context, (_) => _EditPlace(name, about, aboutNeeded, save));

class _EditPlace extends StatefulWidget {
  const _EditPlace(this.name, this.about, this.aboutNeeded, this.save);
  final String? name;
  final String about;
  final bool aboutNeeded;
  final Future<void> Function(Json) save;
  @override
  State<_EditPlace> createState() => _EditPlaceState();
}

class _EditPlaceState extends State<_EditPlace> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name), _about = TextEditingController(text: widget.about);

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          H2((widget.name == null ? 'Edit description' : 'Edit name and description').tr),
          if (widget.name != null) Field('Group name'.tr, _name, hint: 'For example: 5th semester project'.tr, validate: required_, maxLength: 80),
          Field('Description'.tr, _about, hint: 'Who is it for and what is shared here?'.tr, lines: 3, validate: widget.aboutNeeded ? required_ : null, maxLength: 400),
          AsyncButton('Save'.tr, () async {
            if (!_form.currentState!.validate()) return;
            await widget.save({if (widget.name != null) 'name': _name.text.trim(), 'about': _about.text.trim()});
            if (context.mounted) Navigator.pop(context);
          }),
        ]),
      );
}

/// One person in the member list of a group. Its team also gets a menu to give a role or to remove the person.
class GroupPerson extends StatelessWidget {
  const GroupPerson(this.group, this.member, {super.key, required this.sub});
  final Group group;
  final GroupMember member;
  final String sub;

  void _menu(BuildContext context) {
    final repo = context.repos.groups, bus = context.bus, u = member.user, admin = group.membership == 'admin';
    Future<void> role(BuildContext sheet, String r) async {
      Navigator.pop(sheet);
      if (await context.attempt(() => repo.setRole(group.id, u.id, r)) && context.mounted) context.toast('Saved'.tr);
      bus.bump('group${group.id}');
    }

    showSheet<void>(
      context,
      (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H2(u.name),
        MenuLine(LucideIcons.userRound, 'See profile'.tr, () { Navigator.pop(c); openProfile(context, u.id); }),
        if (admin && member.role != 'admin') MenuLine(LucideIcons.shieldCheck, 'Make group admin'.tr, () => role(c, 'admin'), sub: 'Can change everything in this group'.tr, arrow: false),
        if (admin && member.role != 'moderator') MenuLine(LucideIcons.shield, 'Make moderator'.tr, () => role(c, 'moderator'), sub: 'Can approve posts and people'.tr, arrow: false),
        if (admin && member.role != 'member') MenuLine(LucideIcons.userMinus, 'Make normal member'.tr, () => role(c, 'member'), arrow: false),
        MenuLine(LucideIcons.userX, 'Remove from group'.tr, () async {
          Navigator.pop(c);
          if (!await confirm(context, title: 'Remove {0}?'.trf([u.name]), body: 'They also leave the group chat. What they posted stays.'.tr, yes: 'Remove from group'.tr) || !context.mounted) return;
          await context.attempt(() => repo.removeMember(group.id, u.id));
          bus.bump('group${group.id}');
        }, color: C.red, arrow: false),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final can = group.manages && member.user.id != context.session.me?.id && (group.membership == 'admin' || member.role == 'member');
    return PersonRow(member.user, sub: sub, trailing: can ? IconBtn(LucideIcons.ellipsis, 'More options', () => _menu(context), color: C.muted) : null);
  }
}
