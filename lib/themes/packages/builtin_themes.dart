import 'package:material_ui/material_ui.dart';

import '../engine/theme_package.dart';

abstract final class BuiltinThemes {
  static const classic = ThemePackage(
    id: 'classic',
    name: 'Classic Paper',
    tagline: 'Warm, calm and quiet.',
    brightness: Brightness.light,
    primary: Color(0xFF7A4E2D),
    secondary: Color(0xFF3F6E5A),
    background: Color(0xFFF7F1E6),
    backgroundGradient: [Color(0xFFFAF6EE), Color(0xFFF1E8D8)],
    surface: Color(0xFFFFFCF6),
    onSurface: Color(0xFF2E2620),
    headingFont: 'Lora',
    bodyFont: 'Inter',
    pattern: ThemePattern.paper,
  );

  static const midnight = ThemePackage(
    id: 'midnight',
    name: 'Midnight Ink',
    tagline: 'For readers who never sleep.',
    brightness: Brightness.dark,
    primary: Color(0xFF8AB4F8),
    secondary: Color(0xFFF6C177),
    background: Color(0xFF101318),
    backgroundGradient: [Color(0xFF151A22), Color(0xFF0B0D11)],
    surface: Color(0xFF1B2029),
    onSurface: Color(0xFFE4E6EB),
    headingFont: 'Merriweather',
    bodyFont: 'Inter',
    pattern: ThemePattern.grid,
    ornament: '✧',
    shelfColors: [Color(0xFF37404F), Color(0xFF202630)],
  );

  static const firstChapter = ThemePackage(
    id: 'first_chapter',
    name: 'First Chapter',
    tagline: 'Every library starts with one book.',
    brightness: Brightness.light,
    primary: Color(0xFF2E7D6B),
    secondary: Color(0xFFE0A458),
    background: Color(0xFFEFF5EF),
    backgroundGradient: [Color(0xFFF4F9F3), Color(0xFFDDEBDF)],
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1F2D27),
    headingFont: 'Playfair Display',
    bodyFont: 'Source Sans 3',
    pattern: ThemePattern.leaves,
    ornament: '🌿',
    shelfColors: [Color(0xFF9C7A54), Color(0xFF6E5236)],
    rarity: Rarity.rare,
  );

  static const wizardBeginning = ThemePackage(
    id: 'wizard_beginning',
    name: 'Wizarding School — The Beginning',
    tagline: 'Candlelit halls, old parchment and a hat that sorts.',
    brightness: Brightness.dark,
    primary: Color(0xFFD4A537),
    secondary: Color(0xFFB0302A),
    background: Color(0xFF2A0F0E),
    backgroundGradient: [Color(0xFF5A1612), Color(0xFF2A0D0C), Color(0xFF160707)],
    surface: Color(0xFF3B1A16),
    onSurface: Color(0xFFF3E3C3),
    headingFont: 'Cinzel',
    bodyFont: 'EB Garamond',
    pattern: ThemePattern.stars,
    patternColor: Color(0xFFFFD98A),
    ornament: '⚡',
    shelfColors: [Color(0xFF6B3E1E), Color(0xFF3A1E0D)],
    cardRadius: 6,
    rarity: Rarity.epic,
    libraryTitle: 'The Great Library',
  );

  static const wizardLegendary = ThemePackage(
    id: 'wizard_legendary',
    name: 'Wizarding School — Legendary',
    tagline: 'All four houses, all seven years. Mischief managed.',
    brightness: Brightness.dark,
    primary: Color(0xFFFFC94A),
    secondary: Color(0xFF3E8E5E),
    background: Color(0xFF0E0B1A),
    backgroundGradient: [Color(0xFF7A1C1C), Color(0xFF1C2E5C), Color(0xFF14432C), Color(0xFF3B3110)],
    surface: Color(0xFF1C1828),
    onSurface: Color(0xFFF8EDD0),
    headingFont: 'Cinzel Decorative',
    bodyFont: 'Cormorant Garamond',
    pattern: ThemePattern.crests,
    patternColor: Color(0xFFFFE29A),
    ornament: '🦁',
    shelfColors: [Color(0xFF5E3A16), Color(0xFF2B1808)],
    cardRadius: 6,
    rarity: Rarity.legendary,
    libraryTitle: 'The Restricted Section',
  );

  static const arrakis = ThemePackage(
    id: 'desert_planet',
    name: 'Desert Planet',
    tagline: 'The spice must flow. So must the pages.',
    brightness: Brightness.light,
    primary: Color(0xFFB8561B),
    secondary: Color(0xFF2F5D8A),
    background: Color(0xFFF2D7A6),
    backgroundGradient: [Color(0xFFF8E3B5), Color(0xFFE9B978), Color(0xFFD08A4A)],
    surface: Color(0xFFFFF3DC),
    onSurface: Color(0xFF3B2412),
    headingFont: 'Marcellus',
    bodyFont: 'Lato',
    pattern: ThemePattern.dunes,
    patternColor: Color(0xFF9C4A14),
    ornament: '☀',
    shelfColors: [Color(0xFFC48A55), Color(0xFF8A5A2E)],
    cardRadius: 2,
    rarity: Rarity.epic,
    libraryTitle: 'The Sietch Archive',
  );

  static const spiceEmperor = ThemePackage(
    id: 'spice_emperor',
    name: 'Spice Emperor',
    tagline: 'Blue-within-blue eyes. You have seen the whole saga.',
    brightness: Brightness.dark,
    primary: Color(0xFF4FA3FF),
    secondary: Color(0xFFE8963B),
    background: Color(0xFF1A0F08),
    backgroundGradient: [Color(0xFF3A1E0C), Color(0xFF140A05), Color(0xFF07111F)],
    surface: Color(0xFF26170D),
    onSurface: Color(0xFFF5E1C4),
    headingFont: 'Cinzel',
    bodyFont: 'Lato',
    pattern: ThemePattern.dunes,
    patternColor: Color(0xFF4FA3FF),
    ornament: '◉',
    shelfColors: [Color(0xFF5C3A1E), Color(0xFF2C1A0C)],
    cardRadius: 2,
    rarity: Rarity.legendary,
    libraryTitle: 'The Imperial Archive',
  );

  static const galactic = ThemePackage(
    id: 'galactic',
    name: 'Galactic Explorer',
    tagline: 'Ten worlds visited. Infinite to go.',
    brightness: Brightness.dark,
    primary: Color(0xFF7CF4FF),
    secondary: Color(0xFFFF5CAA),
    background: Color(0xFF060A1E),
    backgroundGradient: [Color(0xFF0B1240), Color(0xFF060A1E), Color(0xFF14052A)],
    surface: Color(0xFF111833),
    onSurface: Color(0xFFE3F2FF),
    headingFont: 'Orbitron',
    bodyFont: 'Exo 2',
    pattern: ThemePattern.stars,
    patternColor: Color(0xFFBDEFFF),
    ornament: '✦',
    shelfColors: [Color(0xFF263159), Color(0xFF151C38)],
    cardRadius: 18,
    rarity: Rarity.epic,
    libraryTitle: 'Star Archive',
  );

  static const enchanted = ThemePackage(
    id: 'enchanted_forest',
    name: 'Enchanted Forest',
    tagline: 'Dragons, elves and maps with blank edges.',
    brightness: Brightness.dark,
    primary: Color(0xFF9BD17A),
    secondary: Color(0xFFE6C36A),
    background: Color(0xFF0E1A12),
    backgroundGradient: [Color(0xFF1C3322), Color(0xFF0E1A12)],
    surface: Color(0xFF17281C),
    onSurface: Color(0xFFE8F0DF),
    headingFont: 'Uncial Antiqua',
    bodyFont: 'Alegreya',
    pattern: ThemePattern.runes,
    patternColor: Color(0xFFB9E89A),
    ornament: '🐉',
    shelfColors: [Color(0xFF4E3A22), Color(0xFF2A1F12)],
    rarity: Rarity.epic,
    libraryTitle: 'The Elder Archive',
  );

  static const ember = ThemePackage(
    id: 'ember',
    name: 'Eternal Flame',
    tagline: 'Seven days in a row. Keep the fire burning.',
    brightness: Brightness.dark,
    primary: Color(0xFFFF8A3D),
    secondary: Color(0xFFFFD166),
    background: Color(0xFF1A0B05),
    backgroundGradient: [Color(0xFF3A1206), Color(0xFF1A0B05), Color(0xFF0A0402)],
    surface: Color(0xFF2A140A),
    onSurface: Color(0xFFFFEBD6),
    headingFont: 'Bebas Neue',
    bodyFont: 'Nunito',
    pattern: ThemePattern.embers,
    patternColor: Color(0xFFFFA45C),
    ornament: '🔥',
    shelfColors: [Color(0xFF5A2A12), Color(0xFF2E1408)],
    rarity: Rarity.rare,
  );

  static const bookworm = ThemePackage(
    id: 'bookworm',
    name: 'Old Library',
    tagline: 'Ten books. Mahogany shelves and green lamps.',
    brightness: Brightness.light,
    primary: Color(0xFF1F5C45),
    secondary: Color(0xFF8C2F39),
    background: Color(0xFFE9E2D0),
    backgroundGradient: [Color(0xFFF0EADB), Color(0xFFDCD2B9)],
    surface: Color(0xFFFAF6EA),
    onSurface: Color(0xFF1E2A24),
    headingFont: 'Libre Baskerville',
    bodyFont: 'Crimson Pro',
    pattern: ThemePattern.paper,
    ornament: '📜',
    shelfColors: [Color(0xFF6D2E1F), Color(0xFF3D1910)],
    cardRadius: 8,
    rarity: Rarity.rare,
    libraryTitle: 'Reading Room',
  );

  static const legendaryReader = ThemePackage(
    id: 'legendary_reader',
    name: 'Legendary Reader',
    tagline: 'Fifty books. Black and gold, as you deserve.',
    brightness: Brightness.dark,
    primary: Color(0xFFE7C66B),
    secondary: Color(0xFFFFFFFF),
    background: Color(0xFF0A0A0A),
    backgroundGradient: [Color(0xFF1C1810), Color(0xFF0A0A0A)],
    surface: Color(0xFF16140F),
    onSurface: Color(0xFFF4ECD8),
    headingFont: 'Cinzel Decorative',
    bodyFont: 'Cormorant Garamond',
    pattern: ThemePattern.crests,
    patternColor: Color(0xFFE7C66B),
    ornament: '👑',
    shelfColors: [Color(0xFF2E2614), Color(0xFF14110A)],
    rarity: Rarity.legendary,
    libraryTitle: 'Hall of Legends',
  );

  static const all = [
    classic,
    midnight,
    firstChapter,
    bookworm,
    ember,
    galactic,
    enchanted,
    wizardBeginning,
    wizardLegendary,
    arrakis,
    spiceEmperor,
    legendaryReader,
  ];

  static const freeIds = {'classic', 'midnight'};

  static ThemePackage byId(String? id) => all.where((t) => t.id == id).firstOrNull ?? classic;
}

abstract final class BuiltinTypography {
  static const all = [
    TypographyPack(id: 'modern', name: 'Modern Sans', headingFont: 'Inter', bodyFont: 'Inter'),
    TypographyPack(id: 'bookish', name: 'Bookish Serif', headingFont: 'Lora', bodyFont: 'Lora'),
    TypographyPack(
      id: 'scholar',
      name: 'Scholar',
      headingFont: 'Libre Baskerville',
      bodyFont: 'Crimson Pro',
      rarity: Rarity.rare,
    ),
    TypographyPack(
      id: 'arcane',
      name: 'Arcane Script',
      headingFont: 'Cinzel',
      bodyFont: 'EB Garamond',
      rarity: Rarity.epic,
    ),
    TypographyPack(
      id: 'sandscript',
      name: 'Sand Script',
      headingFont: 'Marcellus',
      bodyFont: 'Lato',
      rarity: Rarity.epic,
    ),
    TypographyPack(
      id: 'starship',
      name: 'Starship',
      headingFont: 'Orbitron',
      bodyFont: 'Exo 2',
      rarity: Rarity.epic,
    ),
    TypographyPack(
      id: 'elvish',
      name: 'Elder Tongue',
      headingFont: 'Uncial Antiqua',
      bodyFont: 'Alegreya',
      rarity: Rarity.epic,
    ),
    TypographyPack(
      id: 'royal',
      name: 'Royal Decree',
      headingFont: 'Cinzel Decorative',
      bodyFont: 'Cormorant Garamond',
      rarity: Rarity.legendary,
    ),
  ];

  static const freeIds = {'modern', 'bookish'};

  static TypographyPack? byId(String? id) => all.where((t) => t.id == id).firstOrNull;
}

abstract final class BuiltinFrames {
  static const all = [
    AvatarFrame(id: 'none', name: 'No frame', colors: []),
    AvatarFrame(id: 'simple', name: 'Ink Ring', colors: [Color(0xFF5D4037), Color(0xFF8D6E63)]),
    AvatarFrame(id: 'leaf', name: 'Laurel', colors: [Color(0xFF2E7D32), Color(0xFFA5D6A7)], rarity: Rarity.rare, badge: '🌿'),
    AvatarFrame(id: 'flame', name: 'Flame', colors: [Color(0xFFFF6F00), Color(0xFFFFD54F)], rarity: Rarity.rare, badge: '🔥'),
    AvatarFrame(id: 'scarlet', name: 'Scarlet & Gold', colors: [Color(0xFF9E1B1B), Color(0xFFE5B73B)], rarity: Rarity.epic, badge: '⚡'),
    AvatarFrame(id: 'sand', name: 'Sandworm', colors: [Color(0xFFB8561B), Color(0xFFF2D7A6)], rarity: Rarity.epic, badge: '☀'),
    AvatarFrame(id: 'nebula', name: 'Nebula', colors: [Color(0xFF7CF4FF), Color(0xFFFF5CAA), Color(0xFF7C4DFF)], rarity: Rarity.epic, badge: '✦'),
    AvatarFrame(
      id: 'houses',
      name: 'Four Houses',
      colors: [Color(0xFFB71C1C), Color(0xFFFFC107), Color(0xFF1565C0), Color(0xFF2E7D32)],
      rarity: Rarity.legendary,
      badge: '🏰',
    ),
    AvatarFrame(id: 'crown', name: 'Golden Crown', colors: [Color(0xFFFFE082), Color(0xFFB8860B), Color(0xFFFFE082)], rarity: Rarity.legendary, badge: '👑'),
  ];

  static const freeIds = {'none', 'simple'};

  static AvatarFrame byId(String? id) => all.where((f) => f.id == id).firstOrNull ?? all.first;
}

abstract final class ReaderFonts {
  static const free = ['Literata', 'Merriweather', 'Lora', 'PT Serif', 'Roboto', 'Open Sans', 'Noto Sans'];
  static const rewards = {
    'EB Garamond': 'first_book',
    'Cormorant Garamond': 'books_10',
    'Cinzel': 'wizard_1',
    'Alegreya': 'author_fan',
    'Exo 2': 'sf_explorer',
  };
}
