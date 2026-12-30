import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import 'common.dart';

/// Camera or gallery. Photos are made smaller first so they upload fast on mobile data.
/// [remove] adds a third choice that takes the photo away.
Future<XFile?> pickPhoto(BuildContext context, {double maxSide = 1920, VoidCallback? remove}) async {
  final source = await showSheet<ImageSource>(
    context,
    (c) => Column(children: [
      MenuLine(LucideIcons.camera, 'Take a photo'.tr, () => Navigator.pop(c, ImageSource.camera), arrow: false),
      MenuLine(LucideIcons.image, 'Choose from gallery'.tr, () => Navigator.pop(c, ImageSource.gallery), arrow: false),
      if (remove != null) MenuLine(LucideIcons.trash2, 'Remove photo'.tr, () { Navigator.pop(c); remove(); }, color: C.red, arrow: false),
    ]),
  );
  if (source == null || !context.mounted) return null;
  return _safe(context, () => ImagePicker().pickImage(source: source, maxWidth: maxSide, maxHeight: maxSide, imageQuality: 85));
}

Future<XFile?> pickVideo(BuildContext context) => _safe(context, () => ImagePicker().pickVideo(source: ImageSource.gallery));

Future<List<XFile>> pickPhotos(BuildContext context, {int limit = 10}) async => await _safe(context, () => ImagePicker().pickMultiImage(maxWidth: 1920, maxHeight: 1920, imageQuality: 85, limit: limit)) ?? [];

Future<T?> _safe<T>(BuildContext context, Future<T?> Function() f) async {
  try {
    return await f();
  } catch (_) {
    if (context.mounted) context.toast('Sutro needs permission to use your camera or photos. Allow it in phone settings.'.tr);
    return null;
  }
}
