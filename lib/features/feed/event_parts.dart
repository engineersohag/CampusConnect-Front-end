import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../shell.dart';
import 'people_sheet.dart';
import 'post_feed.dart';

/// "Friday, 6 February 2026, 10:00 AM"
String eventTime(DateTime d) => '${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d.weekday - 1].tr}, ${longDate(d)}, ${clock(d)}';

/// Little calendar page. Without a date it is only a calendar picture.
class DateTile extends StatelessWidget {
  const DateTile(this.at, {super.key});
  final DateTime? at;
  @override
  Widget build(BuildContext context) => at == null
      ? Icon(LucideIcons.calendar, size: 25, color: C.red)
      : ExcludeSemantics(
          child: Container(
            width: 50,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: C.border)),
            child: Column(children: [
              Container(width: double.infinity, color: C.redFill, alignment: Alignment.center, padding: const EdgeInsets.symmetric(vertical: 3), child: Text(shortMonth(at!), maxLines: 1, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white))),
              Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(num_(at!.day), textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 20, height: 1.15, fontWeight: FontWeight.w700))),
            ]),
          ),
        );
}

/// Time, place, how many people come, and my own answer.
class EventBox extends StatelessWidget {
  const EventBox(this.post, {super.key});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final e = post.event;
    if (e == null) return const SizedBox();
    Widget line(IconData i, String t) => Padding(padding: const EdgeInsets.only(top: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [Padding(padding: const EdgeInsets.only(top: 2), child: Icon(i, size: 17, color: C.muted)), Expanded(child: Text(t, style: const TextStyle(fontSize: 15, height: 1.35)))]));
    Widget choice(String key, IconData i, String label, bool icon) {
      final on = e.mine == key;
      return Expanded(child: Semantics(selected: on, child: SButton.small(label.tr, () => context.attempt(() => context.posts.answerEvent(post.id, on ? null : key)), icon: icon ? i : null, wide: true, kind: on ? Btn.primary : Btn.outline)));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (e.at != null) line(LucideIcons.clock, eventTime(e.at!)),
      if (e.place.isNotEmpty) line(LucideIcons.mapPin, e.place),
      if (e.going + e.interested > 0)
        InkWell(
          onTap: () => showGuests(context, post.id),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Muted([if (e.going > 0) '{0} going'.trf([e.going]), if (e.interested > 0) '{0} interested'.trf([e.interested])].join(', '))),
        )
      else
        gap8,
      e.over
          ? Muted('This event is over'.tr)
          // On a narrow card the words need the whole button.
          : LayoutBuilder(
              builder: (_, box) => Row(spacing: 8, children: [choice('going', LucideIcons.circleCheck, 'Going', box.maxWidth >= 290), choice('interested', LucideIcons.star, 'Interested', box.maxWidth >= 290)]),
            ),
    ]);
  }
}

/// Day, time and place of an event, on the page where it is written or changed.
class EventFields extends StatelessWidget {
  const EventFields({super.key, required this.at, required this.place, required this.onPick});
  final DateTime? at;
  final TextEditingController place;
  final ValueChanged<DateTime> onPick;

  Future<void> _choose(BuildContext context) async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day), start = at ?? today.add(const Duration(days: 1, hours: 10));
    final day = await showDatePicker(context: context, initialDate: start.isBefore(today) ? today : start, firstDate: today, lastDate: today.add(const Duration(days: 730)));
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
    if (time != null) onPick(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FieldLabel('Day and time'.tr),
          const SizedBox(height: 6),
          Material(
            color: C.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: C.border, width: 1.5)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _choose(context),
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(spacing: 10, children: [Icon(LucideIcons.calendar, size: 21, color: C.muted), Expanded(child: Text(at == null ? 'Choose the day and time'.tr : eventTime(at!), style: TextStyle(color: at == null ? C.muted : C.ink)))]),
              ),
            ),
          ),
        ]),
        Field('Place'.tr, place, hint: 'For example: Institute field'.tr, icon: LucideIcons.mapPin, maxLength: 160, optional: true),
      ]);
}

/// Events of my groups and communities that are still to come.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Events'.tr),
        bottomNavigationBar: const SutroNav(null),
        body: const PostFeed('/events', header: [gap8], empty: 'No events are coming up in your groups and communities'),
      );
}

/// Every post with a video that I may see.
class VideosScreen extends StatelessWidget {
  const VideosScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.grey,
        appBar: TopBar('Videos'.tr),
        bottomNavigationBar: const SutroNav(null),
        body: const PostFeed('/videos', header: [gap8], empty: 'No videos yet'),
      );
}
