import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

/// Where ads may appear. Never in chat, stories, alerts, login, profile or badge screens.
enum AdPlace { feed, video, search, alumni, groups }

class AdService {
  static bool ready = false;
  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  static String get unit => defaultTargetPlatform == TargetPlatform.iOS ? AppConfig.adUnitIos : AppConfig.adUnitAndroid;
  static Completer<void>? _starting;

  /// [rating]: the strongest ads allowed, set in the admin panel (G, PG, T or MA).
  static Future<void> limit(String? rating) async {
    if (!supported || rating == null) return;
    try {
      await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: rating));
    } catch (_) {}
  }

  static Future<void> start() async {
    if (!supported || _starting != null) return _starting?.future;
    _starting = Completer();
    try {
      await MobileAds.instance.initialize();
      ready = true;
    } catch (_) {
      // Without ads the app still works.
    }
    _starting!.complete();
  }

  static bool allowed(Session s, AdPlace p) => s.ads['enabled'] == true && (s.ads['places'] as List? ?? const []).contains(p.name);

  /// Counts ads per member and day, so nobody sees more than the limit from the server.
  static Future<bool> takeSlot(int limit) async {
    final prefs = await SharedPreferences.getInstance(), today = DateTime.now().toIso8601String().substring(0, 10);
    final n = prefs.getString('ad_day') == today ? prefs.getInt('ad_count') ?? 0 : 0;
    if (n >= limit) return false;
    await prefs.setString('ad_day', today);
    await prefs.setInt('ad_count', n + 1);
    return true;
  }
}

/// One Google ad, always labelled, that a member can hide. Takes no space until an ad has loaded.
class AdBox extends StatefulWidget {
  const AdBox(this.place, {super.key});
  final AdPlace place;
  bool get big => place == AdPlace.feed || place == AdPlace.video;
  @override
  State<AdBox> createState() => _AdBoxState();
}

enum _AdView { ad, why, gone }

class _AdBoxState extends State<AdBox> with AutomaticKeepAliveClientMixin {
  NativeAd? _ad;
  bool _loaded = false;
  _AdView _view = _AdView.ad;

  @override
  bool get wantKeepAlive => _loaded || _view == _AdView.gone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.session;
    if (!AdService.supported || !AdService.allowed(s, widget.place)) return;
    await AdService.start();
    await AdService.limit(s.ads['rating'] as String?);
    if (!AdService.ready || !await AdService.takeSlot(s.ads['max_per_day'] ?? 12) || !mounted) return;
    NativeTemplateTextStyle text(Color c, double size, {Color? bg}) => NativeTemplateTextStyle(textColor: c, backgroundColor: bg, size: size);
    final ad = _ad = NativeAd(
      adUnitId: AdService.unit,
      request: AdRequest(nonPersonalizedAds: s.settings['personal_ads'] != true),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          if (!mounted) return;
          setState(() => _loaded = true);
          updateKeepAlive();
        },
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
      nativeTemplateStyle: NativeTemplateStyle(templateType: widget.big ? TemplateType.medium : TemplateType.small, mainBackgroundColor: C.card, cornerRadius: 0, callToActionTextStyle: text(Colors.white, 15, bg: C.blueFill), primaryTextStyle: text(C.ink, 16), secondaryTextStyle: text(C.muted, 14), tertiaryTextStyle: text(C.muted, 14)),
    );
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  void _to(_AdView v) => setState(() => _view = v);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // On phones a real test ad loads. Elsewhere the sample version draws the place where it will be.
    final sample = AppConfig.useSample && !AdService.supported && AdService.allowed(context.watch<Session>(), widget.place);
    if (!_loaded && !sample) return const SizedBox();
    final tag = Container(padding: const EdgeInsets.fromLTRB(7, 5, 7, 4), decoration: BoxDecoration(color: C.mutedFill, borderRadius: BorderRadius.circular(4)), child: Text('Ad'.tr, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1, fontWeight: FontWeight.w700)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: C.card,
        shape: Border(top: BorderSide(color: C.pick(0xFFC9CDD2, 0xFF39414B), width: 3), bottom: BorderSide(color: C.pick(0xFFC9CDD2, 0xFF39414B), width: 3)),
        child: switch (_view) {
          _AdView.gone => Padding(padding: const EdgeInsets.fromLTRB(16, 6, 8, 6), child: Row(children: [Expanded(child: Muted('Ad hidden'.tr, size: 15)), SButton.small('Undo'.tr, () => _to(_AdView.ad), kind: Btn.quiet)])),
          _AdView.why => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                Row(spacing: 8, children: [tag, Expanded(child: Bold('Google chose this ad'.tr))]),
                Text('Do not want to see it? Hide it, or change ad choices in Settings.'.tr, style: const TextStyle(fontSize: 15)),
                Wrap(spacing: 8, runSpacing: 8, children: [SButton.small('Hide this ad'.tr, () => _to(_AdView.gone), kind: Btn.primary), SButton.small('Keep it'.tr, () => _to(_AdView.ad), kind: Btn.plain), SButton.small('Ad choices'.tr, () => context.push('/settings'), kind: Btn.quiet)]),
              ]),
            ),
          _AdView.ad => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 6, 0), child: Row(spacing: 8, children: [tag, Expanded(child: Muted('Chosen by Google'.tr)), IconBtn(LucideIcons.info, 'About this ad', () => _to(_AdView.why), color: C.muted, size: 20)])),
              if (sample) _placeholder() else Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: SizedBox(height: widget.big ? 330 : 96, child: AdWidget(ad: _ad!))),
            ]),
        },
      ),
    );
  }

  Widget _placeholder() => Container(
        height: widget.big ? 190 : 84,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        decoration: BoxDecoration(color: C.pick(0xFFF3D9C2, 0xFF4A3015), borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(spacing: 14, children: [Icon(LucideIcons.calculator, size: 34, color: C.brown), Expanded(child: Text('A Google ad shows here on a phone'.tr, style: const TextStyle(fontWeight: FontWeight.w600)))]),
      );
}
