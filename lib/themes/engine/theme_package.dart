import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

enum ThemePattern { none, paper, stars, dunes, grid, leaves, embers, runes, crests }

enum ThemeEffect { none, candles, serpent, moonFrost, blueFlame, phoenix, potions, relics, footprints }

enum MotionLevel {
  off('Off', 0, 0),
  calm('Calm', 0.45, 0.6),
  full('Full', 1, 1);

  const MotionLevel(this.label, this.speed, this.density);

  final String label;
  final double speed;
  final double density;

  static MotionLevel byName(String? name) => values.where((m) => m.name == name).firstOrNull ?? full;
}

class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.level, required super.child});

  final MotionLevel level;

  static MotionLevel of(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return MotionLevel.off;
    return context.dependOnInheritedWidgetOfExactType<MotionScope>()?.level ?? MotionLevel.full;
  }

  @override
  bool updateShouldNotify(MotionScope oldWidget) => oldWidget.level != level;
}

enum Rarity {
  common('Common', Color(0xFF9E9E9E)),
  rare('Rare', Color(0xFF42A5F5)),
  epic('Epic', Color(0xFFAB47BC)),
  legendary('Legendary', Color(0xFFFFB300));

  const Rarity(this.label, this.color);

  final String label;
  final Color color;
}

class ThemePackage {
  const ThemePackage({
    required this.id,
    required this.name,
    required this.tagline,
    required this.brightness,
    required this.primary,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.onSurface,
    this.backgroundGradient,
    this.headingFont = 'Lora',
    this.bodyFont = 'Inter',
    this.pattern = ThemePattern.none,
    this.patternColor,
    this.effect = ThemeEffect.none,
    this.ornament = '❦',
    this.shelfColors = const [Color(0xFF8D6E63), Color(0xFF5D4037)],
    this.cardRadius = 14,
    this.rarity = Rarity.common,
    this.libraryTitle = 'Library',
  });

  final String id;
  final String name;
  final String tagline;
  final Brightness brightness;
  final Color primary;
  final Color secondary;
  final Color background;
  final Color surface;
  final Color onSurface;
  final List<Color>? backgroundGradient;
  final String headingFont;
  final String bodyFont;
  final ThemePattern pattern;
  final Color? patternColor;
  final ThemeEffect effect;
  final String ornament;
  final List<Color> shelfColors;
  final double cardRadius;
  final Rarity rarity;

  final String libraryTitle;

  List<Color> get gradient => backgroundGradient ?? [background, background];

  ThemeData toThemeData({TypographyPack? typography}) {
    final heading = typography?.headingFont ?? headingFont;
    final body = typography?.bodyFont ?? bodyFont;
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    ).copyWith(primary: primary, secondary: secondary, surface: surface, onSurface: onSurface);

    final base = ThemeData(colorScheme: scheme, brightness: brightness, useMaterial3: true);
    final bodyTheme = _font(body, base.textTheme);
    final headingTheme = _font(heading, base.textTheme);
    final textTheme = bodyTheme
        .copyWith(
          displayLarge: headingTheme.displayLarge,
          displayMedium: headingTheme.displayMedium,
          displaySmall: headingTheme.displaySmall,
          headlineLarge: headingTheme.headlineLarge,
          headlineMedium: headingTheme.headlineMedium,
          headlineSmall: headingTheme.headlineSmall,
          titleLarge: headingTheme.titleLarge,
        )
        .apply(bodyColor: onSurface, displayColor: onSurface);

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: surface.withValues(alpha: brightness == Brightness.dark ? 0.82 : 0.9),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: primary.withValues(alpha: 0.18)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface.withValues(alpha: 0.94),
        indicatorColor: primary.withValues(alpha: 0.22),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface),
      dialogTheme: DialogThemeData(backgroundColor: surface),
    );
  }

  static TextTheme _font(String family, TextTheme base) {
    try {
      return GoogleFonts.getTextTheme(family, base);
    } on Exception {
      return base;
    }
  }
}

class TypographyPack {
  const TypographyPack({
    required this.id,
    required this.name,
    required this.headingFont,
    required this.bodyFont,
    this.rarity = Rarity.common,
  });

  final String id;
  final String name;
  final String headingFont;
  final String bodyFont;
  final Rarity rarity;
}

class AvatarFrame {
  const AvatarFrame({required this.id, required this.name, required this.colors, this.rarity = Rarity.common, this.badge});

  final String id;
  final String name;
  final List<Color> colors;
  final Rarity rarity;

  final String? badge;
}
