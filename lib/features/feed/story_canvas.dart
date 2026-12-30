import 'package:material_ui/material_ui.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

const storyColors = {'black': Color(0xFF15181C), 'blue': C.navy, 'gold': C.brownFill, 'teal': C.tealFill};

/// Where something sits on a story. x and y are its middle, from 0 to 1 of the page, so every phone shows it the same.
class Place {
  Place({this.x = .5, this.y = .5, this.scale = 1, this.angle = 0});
  Place.fromJson(Json j) : x = _n(j['x'], .5), y = _n(j['y'], .5), scale = _n(j['scale'], 1), angle = _n(j['angle'], 0);
  double x, y, scale, angle;
  static double _n(Object? v, double or) => v is num ? v.toDouble() : or;
  Json toJson() => {'x': x, 'y': y, 'scale': scale, 'angle': angle};
}

class StoryText extends Place {
  StoryText(this.text, {this.color = Colors.white, this.box = false, super.x, super.y, super.scale, super.angle});
  StoryText.fromJson(super.j)
      : text = '${j['text'] ?? ''}',
        color = Color(0xFF000000 | (int.tryParse('${j['color']}'.replaceFirst('#', ''), radix: 16) ?? 0xFFFFFF)),
        box = j['box'] == true,
        super.fromJson();
  String text;
  Color color;

  /// A dark or light plate behind the words.
  bool box;
  final key = GlobalKey();
  @override
  Json toJson() => {'text': text, 'color': '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}', 'box': box, ...super.toJson()};
}

/// How the member arranged a story.
class StoryLayout {
  StoryLayout({Place? media, List<StoryText>? texts}) : media = media ?? Place(), texts = texts ?? [];
  static StoryLayout? of(Object? j) => j is! Map
      ? null
      : StoryLayout(media: j['media'] is Map ? Place.fromJson(Json.from(j['media'])) : null, texts: [for (final t in j['texts'] as List? ?? const []) StoryText.fromJson(Json.from(t))]);
  Place media;
  final List<StoryText> texts;
}

/// The words of a story, sized for a page of [width]. Also used while writing them.
TextStyle storyTextStyle(double width, Color color, {bool shadow = true}) => TextStyle(
      color: color,
      fontSize: width * .075,
      height: 1.3,
      fontWeight: FontWeight.w700,
      shadows: shadow ? [Shadow(color: color.computeLuminance() > .3 ? const Color(0x99000000) : const Color(0x99FFFFFF), blurRadius: width * .015)] : null,
    );
Color plateFor(Color c) => c.computeLuminance() > .3 ? const Color(0xB8140810) : const Color(0xE6FFFFFF);

/// The 9:16 page of a story. The editor and the player both draw with it, so people see exactly what was made.
class StoryCanvas extends StatelessWidget {
  const StoryCanvas({super.key, required this.layout, required this.background, required this.width, this.media, this.hide});
  final StoryLayout layout;
  final Color background;
  final double width;

  /// A photo or video that fits inside the page before it is moved.
  final Widget? media;

  /// The text that is being written now.
  final StoryText? hide;

  static const ratio = 9 / 16;
  static double widthIn(BoxConstraints c) => c.maxWidth / c.maxHeight > ratio ? c.maxHeight * ratio : c.maxWidth;

  @override
  Widget build(BuildContext context) {
    final w = width, h = width / ratio, m = layout.media;
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: w,
        height: h,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ColoredBox(
            color: background,
            child: Stack(fit: StackFit.expand, children: [
              if (media != null) Transform.translate(offset: Offset((m.x - .5) * w, (m.y - .5) * h), child: Transform.rotate(angle: m.angle, child: Transform.scale(scale: m.scale, child: media))),
              for (final t in layout.texts)
                if (t != hide)
                  Positioned(
                    left: t.x * w,
                    top: t.y * h,
                    child: FractionalTranslation(
                      translation: const Offset(-.5, -.5),
                      child: Transform.rotate(
                        angle: t.angle,
                        child: Transform.scale(
                          scale: t.scale,
                          child: Container(
                            key: t.key,
                            constraints: BoxConstraints(maxWidth: w * .86),
                            padding: EdgeInsets.symmetric(horizontal: w * .035, vertical: w * .015),
                            decoration: t.box ? BoxDecoration(color: plateFor(t.color), borderRadius: BorderRadius.circular(w * .025)) : null,
                            child: Text(t.text, textAlign: TextAlign.center, style: storyTextStyle(w, t.color, shadow: !t.box)),
                          ),
                        ),
                      ),
                    ),
                  ),
            ]),
          ),
        ),
      ),
    );
  }
}
