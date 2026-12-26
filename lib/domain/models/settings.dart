class ProfileSettings {
  const ProfileSettings({
    this.username = 'Reader',
    this.avatarPath,
    this.avatarEmoji = '📚',
    this.appThemeId = 'classic',
    this.profileThemeId,
    this.typographyId,
    this.frameId = 'none',
    this.coverColor,
    this.coverTextColor,
    this.motion = 'full',
  });

  final String motion;

  final int? coverColor;

  final int? coverTextColor;

  final String username;
  final String? avatarPath;
  final String avatarEmoji;
  final String appThemeId;

  final String? profileThemeId;

  final String? typographyId;
  final String frameId;

  ProfileSettings withAppTheme(String id) => copyWith(appThemeId: id, profileThemeId: () => null);

  ProfileSettings copyWith({
    String? username,
    String? Function()? avatarPath,
    String? avatarEmoji,
    String? appThemeId,
    String? Function()? profileThemeId,
    String? Function()? typographyId,
    String? frameId,
    int? Function()? coverColor,
    int? Function()? coverTextColor,
    String? motion,
  }) => ProfileSettings(
    motion: motion ?? this.motion,
    coverColor: coverColor != null ? coverColor() : this.coverColor,
    coverTextColor: coverTextColor != null ? coverTextColor() : this.coverTextColor,
    username: username ?? this.username,
    avatarPath: avatarPath != null ? avatarPath() : this.avatarPath,
    avatarEmoji: avatarEmoji ?? this.avatarEmoji,
    appThemeId: appThemeId ?? this.appThemeId,
    profileThemeId: profileThemeId != null ? profileThemeId() : this.profileThemeId,
    typographyId: typographyId != null ? typographyId() : this.typographyId,
    frameId: frameId ?? this.frameId,
  );

  Map<String, Object?> toJson() => {
    'username': username,
    'avatarPath': avatarPath,
    'avatarEmoji': avatarEmoji,
    'appThemeId': appThemeId,
    'profileThemeId': profileThemeId,
    'typographyId': typographyId,
    'frameId': frameId,
    'coverColor': coverColor,
    'coverTextColor': coverTextColor,
    'motion': motion,
  };

  factory ProfileSettings.fromJson(Map<String, Object?> j) => ProfileSettings(
    username: j['username'] as String? ?? 'Reader',
    avatarPath: j['avatarPath'] as String?,
    avatarEmoji: j['avatarEmoji'] as String? ?? '📚',
    appThemeId: j['appThemeId'] as String? ?? 'classic',
    profileThemeId: j['profileThemeId'] as String?,
    typographyId: j['typographyId'] as String?,
    frameId: j['frameId'] as String? ?? 'none',
    coverColor: (j['coverColor'] as num?)?.toInt(),
    coverTextColor: (j['coverTextColor'] as num?)?.toInt(),
    motion: j['motion'] as String? ?? 'full',
  );
}

enum ReaderMode { paged, scroll }

enum ReaderPalette {
  paper(0xFFFBF7EF, 0xFF2B2622),
  white(0xFFFFFFFF, 0xFF1A1A1A),
  sepia(0xFFF1E4C8, 0xFF4A3B2A),
  gray(0xFF3A3A3C, 0xFFE5E5E7),
  night(0xFF111111, 0xFFB9B4AA),
  theme(0, 0),

  custom(0, 0);

  const ReaderPalette(this.background, this.foreground);

  final int background;
  final int foreground;
}

class ReaderSettings {
  const ReaderSettings({
    this.fontSize = 18,
    this.lineHeight = 1.5,
    this.letterSpacing = 0,
    this.horizontalMargin = 20,
    this.paragraphSpacing = 1.0,
    this.justify = true,
    this.fontFamily = 'Literata',
    this.fontWeight = 400,
    this.italic = false,
    this.palette = ReaderPalette.paper,
    this.customBackground = 0xFFFBF7EF,
    this.customForeground = 0xFF2B2622,
    this.mode = ReaderMode.paged,
    this.keepScreenOn = false,
  });

  final double fontSize;
  final double lineHeight;
  final double letterSpacing;
  final double horizontalMargin;

  final double paragraphSpacing;
  final bool justify;
  final String fontFamily;

  final int fontWeight;
  final bool italic;
  final ReaderPalette palette;

  final int customBackground;
  final int customForeground;
  final ReaderMode mode;
  final bool keepScreenOn;

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? letterSpacing,
    double? horizontalMargin,
    double? paragraphSpacing,
    bool? justify,
    String? fontFamily,
    int? fontWeight,
    bool? italic,
    ReaderPalette? palette,
    int? customBackground,
    int? customForeground,
    ReaderMode? mode,
    bool? keepScreenOn,
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    horizontalMargin: horizontalMargin ?? this.horizontalMargin,
    paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    justify: justify ?? this.justify,
    fontFamily: fontFamily ?? this.fontFamily,
    fontWeight: fontWeight ?? this.fontWeight,
    italic: italic ?? this.italic,
    palette: palette ?? this.palette,
    customBackground: customBackground ?? this.customBackground,
    customForeground: customForeground ?? this.customForeground,
    mode: mode ?? this.mode,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
  );

  Map<String, Object?> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'letterSpacing': letterSpacing,
    'horizontalMargin': horizontalMargin,
    'paragraphSpacing': paragraphSpacing,
    'justify': justify,
    'fontFamily': fontFamily,
    'fontWeight': fontWeight,
    'italic': italic,
    'palette': palette.name,
    'customBackground': customBackground,
    'customForeground': customForeground,
    'mode': mode.name,
    'keepScreenOn': keepScreenOn,
  };

  factory ReaderSettings.fromJson(Map<String, Object?> j) => ReaderSettings(
    fontSize: (j['fontSize'] as num?)?.toDouble() ?? 18,
    lineHeight: (j['lineHeight'] as num?)?.toDouble() ?? 1.5,
    letterSpacing: (j['letterSpacing'] as num?)?.toDouble() ?? 0,
    horizontalMargin: (j['horizontalMargin'] as num?)?.toDouble() ?? 20,
    paragraphSpacing: (j['paragraphSpacing'] as num?)?.toDouble() ?? 1.0,
    justify: j['justify'] as bool? ?? true,
    fontFamily: j['fontFamily'] as String? ?? 'Literata',
    fontWeight: ((j['fontWeight'] as num?)?.toInt() ?? 400).clamp(100, 900),
    italic: j['italic'] as bool? ?? false,
    palette: ReaderPalette.values.where((p) => p.name == j['palette']).firstOrNull ?? ReaderPalette.paper,
    customBackground: (j['customBackground'] as num?)?.toInt() ?? 0xFFFBF7EF,
    customForeground: (j['customForeground'] as num?)?.toInt() ?? 0xFF2B2622,
    mode: ReaderMode.values.where((m) => m.name == j['mode']).firstOrNull ?? ReaderMode.paged,
    keepScreenOn: j['keepScreenOn'] as bool? ?? false,
  );
}

class ReadingGoals {
  const ReadingGoals({this.dailyMinutes = 30, this.dailyPages = 20, this.monthlyBooks = 2, this.yearlyBooks = 24});

  final int dailyMinutes;
  final int dailyPages;
  final int monthlyBooks;
  final int yearlyBooks;

  Map<String, Object?> toJson() => {
    'dailyMinutes': dailyMinutes,
    'dailyPages': dailyPages,
    'monthlyBooks': monthlyBooks,
    'yearlyBooks': yearlyBooks,
  };

  factory ReadingGoals.fromJson(Map<String, Object?> j) => ReadingGoals(
    dailyMinutes: j['dailyMinutes'] as int? ?? 30,
    dailyPages: j['dailyPages'] as int? ?? 20,
    monthlyBooks: j['monthlyBooks'] as int? ?? 2,
    yearlyBooks: j['yearlyBooks'] as int? ?? 24,
  );
}
