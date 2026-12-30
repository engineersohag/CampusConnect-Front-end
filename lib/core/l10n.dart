import 'package:flutter/foundation.dart';
import 'strings_bn.dart';

/// Small translator: the English text is the key, Bangla comes from strings_bn.dart.
class Lang {
  static final code = ValueNotifier<String>('en');
  static bool get bn => code.value == 'bn';

  /// Texts without a Bangla version that were shown. Only filled in debug builds, for the tests.
  static final missing = <String>{};
  static String _lookup(String en) {
    final t = stringsBn[en];
    assert(t != null || en.isEmpty || missing.add(en) || true);
    return t ?? en;
  }
}

extension Tr on String {
  String get tr => Lang.bn ? Lang._lookup(this) : this;

  /// Fills {0}, {1}... after translating.
  String trf(List<Object?> a) {
    var s = tr;
    for (var i = 0; i < a.length; i++) {
      s = s.replaceAll('{$i}', a[i] is num ? num_(a[i] as num) : '${a[i]}');
    }
    return s;
  }
}

const _bnDigits = '০১২৩৪৫৬৭৮৯';
String digits(String s) => Lang.bn ? s.replaceAllMapped(RegExp(r'\d'), (m) => _bnDigits[int.parse(m[0]!)]) : s;

/// 1240 becomes 1,240 (or ১,২৪০).
String num_(num n) => digits(n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ','));

String ordinal(int n) {
  if (Lang.bn) return const ['', '১ম', '২য়', '৩য়', '৪র্থ', '৫ম', '৬ষ্ঠ', '৭ম', '৮ম'][n.clamp(0, 8)];
  return '$n${const {1: 'st', 2: 'nd', 3: 'rd'}[n] ?? 'th'}';
}

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String longDate(DateTime d) => digits('${d.day} ${_months[d.month - 1].tr} ${d.year}');

/// Three letters in English, the whole word in Bangla.
String shortMonth(DateTime d) => Lang.bn ? _months[d.month - 1].tr : _months[d.month - 1].substring(0, 3);

String clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return digits('$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}');
}

String duration(int seconds) {
  final h = seconds ~/ 3600, m = seconds % 3600 ~/ 60, s = (seconds % 60).toString().padLeft(2, '0');
  return digits(h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s');
}

/// "2 hours ago". Short form for chat lists and comments: "2h".
String ago(DateTime d, {bool short = false}) {
  final x = DateTime.now().difference(d);
  if (x.inMinutes < 1) return (short ? 'now' : 'Just now').tr;
  if (short) {
    if (x.inMinutes < 60) return '{0}m'.trf([x.inMinutes]);
    if (x.inHours < 24) return '{0}h'.trf([x.inHours]);
    if (x.inDays < 7) return '{0}d'.trf([x.inDays]);
    return digits('${d.day}/${d.month}');
  }
  if (x.inMinutes < 60) return (x.inMinutes == 1 ? '{0} minute ago' : '{0} minutes ago').trf([x.inMinutes]);
  if (x.inHours < 24) return (x.inHours == 1 ? '{0} hour ago' : '{0} hours ago').trf([x.inHours]);
  if (x.inDays == 1) return 'Yesterday'.tr;
  if (x.inDays < 30) return '{0} days ago'.trf([x.inDays]);
  return longDate(d);
}

/// A limit set in the admin panel, such as 1 GB or 500 MB.
String sizeLimit(int mb) => mb % 1024 == 0 ? '{0} GB'.trf([mb ~/ 1024]) : '{0} MB'.trf([mb]);

String dayLabel(DateTime d) {
  final n = DateTime.now(), days = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return '${days == 0 ? 'Today'.tr : days == 1 ? 'Yesterday'.tr : longDate(d)}, ${clock(d)}';
}

String fileSize(int bytes) {
  const mb = 1024 * 1024;
  if (bytes >= 1000 * mb) return '${digits((bytes / (1024 * mb)).toStringAsFixed(1))} GB';
  if (bytes >= mb) return '${digits((bytes / mb).toStringAsFixed(bytes < 10 * mb ? 1 : 0))} MB';
  return '${num_(bytes / 1024)} KB';
}
