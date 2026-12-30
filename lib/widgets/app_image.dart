import 'dart:io' show File;
import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';

/// Shows a picture from the internet, from the phone or from the app itself.
class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.label});
  final String? url;
  final double? width, height;
  final BoxFit fit;
  final String? label;

  static ImageProvider? provider(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('asset:')) return AssetImage(url.substring(6));
    if (url.startsWith('file:') && !kIsWeb) return FileImage(File(url.substring(5)));
    return NetworkImage(url);
  }

  @override
  Widget build(BuildContext context) {
    final p = provider(url);
    Widget blank([IconData i = LucideIcons.image]) => Container(width: width, height: height, color: C.tint, alignment: Alignment.center, child: Icon(i, color: C.blue, size: 26));
    if (p == null) return blank();
    return Image(image: p, width: width, height: height, fit: fit, semanticLabel: label, excludeFromSemantics: label == null, gaplessPlayback: true, errorBuilder: (_, _, _) => blank(LucideIcons.imageOff), loadingBuilder: (_, child, e) => e == null ? child : Container(width: width, height: height, color: C.grey));
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.user, {super.key, this.size = 48, this.ring, this.ringWidth = 0, this.online = false, this.square = false});
  final User? user;
  final double size, ringWidth;
  final Color? ring;
  final bool online, square;

  @override
  Widget build(BuildContext context) {
    final p = AppImage.provider(user?.avatar);
    final name = user?.name ?? '';
    final initials = name.replaceFirst('Md. ', '').split(' ').where((s) => s.isNotEmpty).take(2).map((s) => s.characters.first).join().toUpperCase();
    final fill = [C.blueFill, C.tealFill, C.brownFill, C.navy, const Color(0xFF7A3E5E)][(user?.id ?? 0) % 5];
    final inner = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: ring == null ? null : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: ringWidth)),
      decoration: BoxDecoration(shape: square ? BoxShape.rectangle : BoxShape.circle, borderRadius: square ? BorderRadius.circular(6) : null, color: fill),
      alignment: Alignment.center,
      child: p == null
          ? Text(initials, textScaler: TextScaler.noScaling, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * .36, height: 1))
          : Image(image: p, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
    );
    return Semantics(
      label: name,
      image: true,
      excludeSemantics: true,
      child: !online
          ? inner
          : Stack(clipBehavior: Clip.none, children: [
              inner,
              Positioned(right: 1, bottom: 1, child: Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1E9E63), border: Border.all(color: C.card, width: 2.5)))),
            ]),
    );
  }
}

/// Two faces for a group chat.
class DuoAvatar extends StatelessWidget {
  const DuoAvatar(this.people, {super.key, this.size = 54});
  final List<User> people;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: C.tint), child: Icon(LucideIcons.users, color: C.blue, size: size * .45));
    if (people.length == 1) return Avatar(people.first, size: size);
    final s = size * .68;
    return SizedBox(width: size, height: size, child: Stack(children: [Positioned(right: 0, top: 0, child: Avatar(people[0], size: s)), Positioned(left: 0, bottom: 0, child: Avatar(people[1], size: s, ring: C.card, ringWidth: 2.5))]));
  }
}

class SutroMark extends StatelessWidget {
  const SutroMark(this.size, {super.key, this.dark = false});
  final double size;
  final bool dark;
  @override
  Widget build(BuildContext context) => Image.asset(dark || C.isDark ? 'assets/brand/mark_dark_orbit.png' : 'assets/brand/mark_light.png', width: size, height: size, semanticLabel: 'Sutro logo'.tr, filterQuality: FilterQuality.medium);
}
