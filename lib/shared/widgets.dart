import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/providers.dart';
import '../core/database/app_database.dart';
import '../domain/models/settings.dart';
import '../themes/engine/theme_package.dart';
import '../themes/packages/builtin_themes.dart';

class BookCover extends ConsumerWidget {
  const BookCover({super.key, required this.book, this.width = 110, this.radius = 8, this.showProgress = true});

  final Book book;
  final double width;
  final double radius;
  final bool showProgress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(storageProvider);
    final coverPath = book.coverFile == null ? null : storage.coverFile(book.coverFile!).path;
    final height = width * 1.5;
    final scheme = Theme.of(context).colorScheme;

    Widget cover = coverPath != null && File(coverPath).existsSync()
        ? Image.file(
            File(coverPath),
            width: width,
            height: height,
            fit: BoxFit.cover,
            cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
            errorBuilder: (_, _, _) => GeneratedCover(book: book, width: width),
          )
        : GeneratedCover(book: book, width: width);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(2, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          cover,
          if (showProgress && book.progress > 0 && book.status != ReadingStatus.finished)
            Align(
              alignment: Alignment.bottomCenter,
              child: LinearProgressIndicator(
                value: book.progress,
                minHeight: 4,
                backgroundColor: Colors.black26,
                color: scheme.primary,
              ),
            ),
          if (book.status == ReadingStatus.finished && showProgress)
            Positioned(
              right: 4,
              top: 4,
              child: CircleAvatar(
                radius: width / 10,
                backgroundColor: scheme.primary,
                child: Icon(Icons.check, size: width / 8, color: scheme.onPrimary),
              ),
            ),
          if (book.favorite && showProgress)
            Positioned(left: 4, top: 4, child: Icon(Icons.favorite, color: Colors.redAccent, size: width / 7)),
        ],
      ),
    );
  }
}

class GeneratedCover extends ConsumerWidget {
  const GeneratedCover({super.key, required this.book, required this.width, this.colorOverride, this.textColorOverride});

  final Book book;
  final double width;

  final Color? colorOverride;
  final Color? textColorOverride;

  static List<Color> gradientFrom(Color base) {
    final hsl = HSLColor.fromColor(base);
    return [base, hsl.withLightness((hsl.lightness - 0.22).clamp(0.0, 1.0)).toColor()];
  }

  static const _palettes = [
    [Color(0xFF355C7D), Color(0xFF6C5B7B)],
    [Color(0xFF7B4397), Color(0xFFDC2430)],
    [Color(0xFF134E5E), Color(0xFF71B280)],
    [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
    [Color(0xFFB24592), Color(0xFFF15F79)],
    [Color(0xFF3A1C71), Color(0xFFD76D77)],
    [Color(0xFF4B6CB7), Color(0xFF182848)],
    [Color(0xFF8C5A2B), Color(0xFF3F2512)],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value ?? const ProfileSettings();
    final base = colorOverride ?? (profile.coverColor == null ? null : Color(profile.coverColor!));
    final colors = base != null ? gradientFrom(base) : _palettes[book.title.hashCode.abs() % _palettes.length];
    final ink = textColorOverride ?? (profile.coverTextColor == null ? Colors.white : Color(profile.coverTextColor!));
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      ),
      padding: EdgeInsets.all(width * 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 2, width: width * 0.3, color: ink.withValues(alpha: 0.54)),
          SizedBox(height: width * 0.06),
          Expanded(
            child: Text(
              book.title,
              maxLines: 5,
              overflow: TextOverflow.fade,
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w700,
                fontSize: width * 0.12,
                height: 1.15,
              ),
            ),
          ),
          Text(
            book.author,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: ink.withValues(alpha: 0.7), fontSize: width * 0.085),
          ),
          SizedBox(height: width * 0.04),
          Text(
            book.format.toUpperCase(),
            style: TextStyle(color: ink.withValues(alpha: 0.38), fontSize: width * 0.07, letterSpacing: 1.5),
          ),
        ],
      ),
    );
  }
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.profile, this.size = 96});

  final ProfileSettings profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final frame = BuiltinFrames.byId(profile.frameId);
    return FramedAvatar(frame: frame, size: size, avatarPath: profile.avatarPath, emoji: profile.avatarEmoji);
  }
}

class FramedAvatar extends StatelessWidget {
  const FramedAvatar({super.key, required this.frame, required this.size, this.avatarPath, this.emoji = '📚'});

  final AvatarFrame frame;
  final double size;
  final String? avatarPath;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasFrame = frame.colors.isNotEmpty;
    final ring = hasFrame ? size * 0.07 : 0.0;
    final inner = ClipOval(
      child: Container(
        color: scheme.primaryContainer,
        width: size - ring * 2,
        height: size - ring * 2,
        alignment: Alignment.center,
        child: avatarPath != null && File(avatarPath!).existsSync()
            ? Image.file(File(avatarPath!), fit: BoxFit.cover, width: size, height: size)
            : Text(emoji, style: TextStyle(fontSize: size * 0.45)),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (hasFrame) _FrameRing(frame: frame, size: size),
          inner,
          if (frame.badge != null)
            Positioned(
              right: -size * 0.02,
              bottom: -size * 0.02,
              child: Container(
                padding: EdgeInsets.all(size * 0.04),
                decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
                child: Text(frame.badge!, style: TextStyle(fontSize: size * 0.16)),
              ),
            ),
        ],
      ),
    );
  }
}

class _FrameRing extends StatefulWidget {
  const _FrameRing({required this.frame, required this.size});

  final AvatarFrame frame;
  final double size;

  @override
  State<_FrameRing> createState() => _FrameRingState();
}

class _FrameRingState extends State<_FrameRing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  bool get _fancy => widget.frame.rarity.index >= Rarity.epic.index;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_FrameRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate = _fancy && MotionScope.of(context) != MotionLevel.off;
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.frame.colors;
    final size = widget.size;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final v = _controller.value;
        final pulse = _fancy ? 0.5 + 0.5 * math.sin(v * math.pi * 4) : 0.0;
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [...colors, colors.first],
              transform: GradientRotation(v * math.pi * 2),
            ),
            boxShadow: [
              BoxShadow(
                color: colors.first.withValues(alpha: 0.45 + 0.25 * pulse),
                blurRadius: size * (0.12 + 0.08 * pulse),
              ),
            ],
          ),
        );
      },
    );
  }
}

class RarityChip extends StatelessWidget {
  const RarityChip(this.rarity, {super.key});

  final Rarity rarity;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: rarity.color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: rarity.color.withValues(alpha: 0.6)),
    ),
    child: Text(
      rarity.label,
      style: TextStyle(fontSize: 11, color: rarity.color, fontWeight: FontWeight.w600),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        ?trailing,
      ],
    ),
  );
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: t.colorScheme.primary), const SizedBox(height: 6)],
            
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, maxLines: 1, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Text(label, style: t.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children, this.columns = 3, this.spacing = 8});

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += columns) ...[
        if (i > 0) SizedBox(height: spacing),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = i; j < i + columns; j++) ...[
                if (j > i) SizedBox(width: spacing),
                Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

String formatDuration(Duration d) {
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

const languageNames = {
  'en': 'English',
  'ru': 'Русский',
  'uk': 'Українська',
  'de': 'Deutsch',
  'fr': 'Français',
  'es': 'Español',
  'it': 'Italiano',
  'pl': 'Polski',
  'ja': '日本語',
  'zh': '中文',
};

String languageName(String? code) => code == null ? 'Unknown' : (languageNames[code] ?? code.toUpperCase());
