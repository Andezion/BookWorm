import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/book_document.dart';
import '../../domain/models/settings.dart';
import '../../themes/engine/theme_package.dart';

(Color background, Color foreground) readerColors(ReaderSettings s, ThemePackage theme) => switch (s.palette) {
  ReaderPalette.theme => (theme.surface, theme.onSurface),
  ReaderPalette.custom => (Color(s.customBackground), Color(s.customForeground)),
  final p => (Color(p.background), Color(p.foreground)),
};

class ReaderStyle {
  ReaderStyle({required this.settings, required this.foreground, required this.textScaler, required this.accent});

  final ReaderSettings settings;
  final Color foreground;
  final Color accent;
  final TextScaler textScaler;

  late final FontWeight bodyWeight = weightFrom(settings.fontWeight);

  late final FontWeight boldWeight = weightFrom(settings.fontWeight >= 600 ? 900 : settings.fontWeight + 300);

  late final TextStyle base = _font(settings.fontFamily, bodyWeight, settings.italic).copyWith(
    fontSize: settings.fontSize,
    height: settings.lineHeight,
    letterSpacing: settings.letterSpacing,
    color: foreground,
    fontWeight: bodyWeight,
    fontStyle: settings.italic ? FontStyle.italic : FontStyle.normal,
  );

  static FontWeight weightFrom(int w) => FontWeight.values[((w.clamp(100, 900) ~/ 100) - 1)];

  static TextStyle _font(String family, FontWeight weight, bool italic) {
    try {
      return GoogleFonts.getFont(family, fontWeight: weight, fontStyle: italic ? FontStyle.italic : FontStyle.normal);
    } on Exception {
      return const TextStyle(fontFamily: 'serif');
    }
  }

  double get paragraphSpacing => settings.fontSize * 0.55 * settings.paragraphSpacing;

  TextStyle heading(int level) => base.copyWith(
    fontSize: settings.fontSize * (level <= 1 ? 1.55 : level == 2 ? 1.35 : 1.15),
    fontWeight: boldWeight,
    fontStyle: FontStyle.normal,
    height: 1.25,
  );

  EdgeInsets paddingFor(DocBlock block) => switch (block) {
    HeadingBlock(:final level) => EdgeInsets.only(top: settings.fontSize * (level <= 2 ? 1.2 : 0.6), bottom: paragraphSpacing),
    ParagraphBlock(style: ParagraphStyle.quote) => EdgeInsets.only(left: settings.fontSize * 1.2, bottom: paragraphSpacing),
    ParagraphBlock(style: ParagraphStyle.poem) => EdgeInsets.only(left: settings.fontSize * 1.6, bottom: paragraphSpacing * 0.3),
    _ => EdgeInsets.only(bottom: paragraphSpacing),
  };

  TextAlign alignFor(DocBlock block) => switch (block) {
    HeadingBlock() => TextAlign.center,
    ParagraphBlock(style: ParagraphStyle.center) => TextAlign.center,
    ParagraphBlock(style: ParagraphStyle.poem) => TextAlign.left,
    _ => settings.justify ? TextAlign.justify : TextAlign.left,
  };

  InlineSpan? spanFor(DocBlock block) => switch (block) {
    HeadingBlock(:final text, :final level) => TextSpan(text: text, style: heading(level)),
    ParagraphBlock(:final runs, :final style) => TextSpan(
      style: style == ParagraphStyle.quote ? base.copyWith(fontStyle: FontStyle.italic) : base,
      children: [
        for (final r in runs)
          TextSpan(
            text: r.text,
            style: (r.bold || r.italic)
                ? TextStyle(
                    fontWeight: r.bold ? boldWeight : null,
                    fontStyle: r.italic ? (settings.italic ? FontStyle.normal : FontStyle.italic) : null,
                  )
                : null,
          ),
      ],
    ),
    SeparatorBlock() => TextSpan(text: '*   *   *', style: base.copyWith(color: foreground.withValues(alpha: 0.5))),
    ImageBlock() => null,
  };

  TextPainter painterFor(DocBlock block, double width) {
    final pad = paddingFor(block);
    return TextPainter(
      text: spanFor(block),
      textAlign: alignFor(block) == TextAlign.justify ? TextAlign.justify : alignFor(block),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: (width - pad.horizontal).clamp(1, double.infinity));
  }
}

class BlockText extends StatelessWidget {
  const BlockText({super.key, required this.block, required this.style});

  final DocBlock block;
  final ReaderStyle style;

  @override
  Widget build(BuildContext context) {
    final span = style.spanFor(block);
    if (span == null) return const SizedBox.shrink();
    final align = block is SeparatorBlock ? TextAlign.center : style.alignFor(block);
    return Padding(
      padding: style.paddingFor(block),
      child: SizedBox(
        width: double.infinity,
        child: RichText(text: span, textAlign: align, textScaler: style.textScaler),
      ),
    );
  }
}
