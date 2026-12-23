import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/settings.dart';
import '../../shared/color_picker.dart';
import '../../themes/packages/builtin_themes.dart';
import '../achievements/achievement_catalog.dart';
import 'block_style.dart';

class ReaderChrome extends StatelessWidget {
  const ReaderChrome({
    super.key,
    required this.title,
    required this.subtitle,
    required this.chapterIndex,
    required this.chapterCount,
    required this.progress,
    required this.onClose,
    required this.onContents,
    required this.onDismiss,
    this.onSettings,
    this.onBookmark,
    this.onChapter,
    this.onFinish,
    this.pageLabel,
  });

  final String title;
  final String subtitle;
  final int chapterIndex;
  final int chapterCount;
  final double progress;
  final VoidCallback onClose;
  final VoidCallback onContents;
  final VoidCallback? onSettings;
  final VoidCallback onDismiss;
  final VoidCallback? onBookmark;
  final ValueChanged<int>? onChapter;
  final VoidCallback? onFinish;
  final String? pageLabel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final bar = t.colorScheme.surface.withValues(alpha: 0.97);
    return Column(
      children: [
        Material(
          color: bar,
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                IconButton(onPressed: onClose, icon: const Icon(Icons.arrow_back)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleSmall),
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (onBookmark != null)
                  IconButton(tooltip: 'Add bookmark', onPressed: onBookmark, icon: const Icon(Icons.bookmark_add_outlined)),
                IconButton(tooltip: 'Contents', onPressed: onContents, icon: const Icon(Icons.toc)),
                if (onSettings != null)
                  IconButton(tooltip: 'Reading settings', onPressed: onSettings, icon: const Icon(Icons.text_fields)),
              ],
            ),
          ),
        ),
        Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onDismiss)),
        Material(
          color: bar,
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text('${(progress * 100).toStringAsFixed(1)}%', style: t.textTheme.labelMedium),
                    const Spacer(),
                    Text(pageLabel ?? 'Chapter ${chapterIndex + 1} of $chapterCount', style: t.textTheme.labelMedium),
                  ],
                ),
                if (onChapter != null && chapterCount > 1)
                  Slider(
                    value: chapterIndex.toDouble(),
                    max: (chapterCount - 1).toDouble(),
                    divisions: chapterCount - 1,
                    label: 'Chapter ${chapterIndex + 1}',
                    onChanged: (v) => onChapter!(v.round()),
                  ),
                if (onFinish != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onFinish,
                      icon: const Icon(Icons.emoji_events_outlined),
                      label: const Text('Mark as finished'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ContentsSheet extends ConsumerWidget {
  const ContentsSheet({super.key, required this.bookId, required this.chapters, required this.currentChapter});

  final int bookId;
  final List<String> chapters;
  final int currentChapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarks = ref.watch(bookmarksProvider(bookId)).value ?? const [];
    final repo = ref.read(readingRepositoryProvider);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => DefaultTabController(
        length: 2,
        child: Column(
          children: [
            TabBar(tabs: [const Tab(text: 'Contents'), Tab(text: 'Bookmarks (${bookmarks.length})')]),
            Expanded(
              child: TabBarView(
                children: [
                  ListView.builder(
                    controller: scroll,
                    itemCount: chapters.length,
                    itemBuilder: (_, i) => ListTile(
                      selected: i == currentChapter,
                      leading: Text('${i + 1}'),
                      title: Text(chapters[i], maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.pop(context, (i, 0)),
                    ),
                  ),
                  bookmarks.isEmpty
                      ? const Center(child: Text('No bookmarks yet.\nTap the bookmark icon while reading.', textAlign: TextAlign.center))
                      : ListView(
                          children: [
                            for (final b in bookmarks)
                              ListTile(
                                leading: const Icon(Icons.bookmark),
                                title: Text(b.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                  '${(b.progress * 100).toStringAsFixed(1)}%${b.note == null ? '' : ' · ${b.note}'}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  final pos = (jsonDecode(b.position) as Map).cast<String, Object?>();
                                  Navigator.pop(context, ((pos['c'] ?? pos['p'] ?? 0) as int, (pos['o'] ?? 0) as int));
                                },
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'delete') {
                                      await repo.deleteBookmark(b.id);
                                    } else {
                                      final c = TextEditingController(text: b.note);
                                      final note = await showDialog<String>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Note'),
                                          content: TextField(controller: c, maxLines: 5, autofocus: true),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                                            FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
                                          ],
                                        ),
                                      );
                                      if (note != null) await repo.updateBookmarkNote(b.id, note.trim().isEmpty ? null : note.trim());
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'note', child: Text('Edit note')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReaderSettingsSheet extends StatelessWidget {
  const ReaderSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.6,
    maxChildSize: 0.92,
    builder: (context, scroll) => ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: const [ReaderSettingsControls()],
    ),
  );
}

class ReaderSettingsControls extends ConsumerWidget {
  const ReaderSettingsControls({super.key});

  static const weightNames = {
    100: 'Thin',
    200: 'Extra light',
    300: 'Light',
    400: 'Regular',
    500: 'Medium',
    600: 'Semi-bold',
    700: 'Bold',
    800: 'Extra bold',
    900: 'Black',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    final unlocks = ref.watch(unlocksProvider);
    final appTheme = ref.watch(appThemeProvider);
    final t = Theme.of(context);
    void set(ReaderSettings Function(ReaderSettings) f) => updateReaderSettings(ref, f);

    Widget slider(String label, double value, double min, double max, int divisions, ValueChanged<double> onChanged, String Function(double) fmt) =>
        Row(
          children: [
            SizedBox(width: 92, child: Text(label, style: t.textTheme.bodyMedium)),
            Expanded(
              child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
            ),
            SizedBox(width: 72, child: Text(fmt(value), textAlign: TextAlign.end)),
          ],
        );

    Widget header(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: t.textTheme.titleSmall),
    );

    Future<void> pickReaderColor({required bool background}) async {
      final (bg, fg) = readerColors(s, appTheme);
      final picked = await pickColor(
        context,
        title: background ? 'Page colour' : 'Text colour',
        initial: background ? bg : fg,
      );
      if (picked == null) return;
      set(
        (x) => x.copyWith(
          palette: ReaderPalette.custom,
          customBackground: (background ? picked : bg).toARGB32(),
          customForeground: (background ? fg : picked).toARGB32(),
        ),
      );
    }

    final fonts = [...ReaderFonts.free, ...ReaderFonts.rewards.keys];
    final (bg, fg) = readerColors(s, appTheme);
    final weight = (s.fontWeight ~/ 100 * 100).clamp(100, 900);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<ReaderMode>(
          segments: const [
            ButtonSegment(value: ReaderMode.paged, icon: Icon(Icons.auto_stories), label: Text('Pages')),
            ButtonSegment(value: ReaderMode.scroll, icon: Icon(Icons.swap_vert), label: Text('Scroll')),
          ],
          selected: {s.mode},
          onSelectionChanged: (v) => set((x) => x.copyWith(mode: v.first)),
        ),

        header('Text'),
        slider('Size', s.fontSize, 10, 40, 30, (v) => set((x) => x.copyWith(fontSize: v)), (v) => v.round().toString()),
        slider(
          'Weight',
          weight.toDouble(),
          100,
          900,
          8,
          (v) => set((x) => x.copyWith(fontWeight: v.round())),
          (v) => weightNames[v.round()] ?? '',
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Italic'),
          value: s.italic,
          onChanged: (v) => set((x) => x.copyWith(italic: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Justify text'),
          value: s.justify,
          onChanged: (v) => set((x) => x.copyWith(justify: v)),
        ),

        header('Spacing'),
        slider('Lines', s.lineHeight, 1.0, 2.5, 30, (v) => set((x) => x.copyWith(lineHeight: v)), (v) => v.toStringAsFixed(2)),
        slider('Letters', s.letterSpacing, -1, 3, 40, (v) => set((x) => x.copyWith(letterSpacing: v)), (v) => v.toStringAsFixed(1)),
        slider('Paragraphs', s.paragraphSpacing, 0, 3, 30, (v) => set((x) => x.copyWith(paragraphSpacing: v)), (v) => '×${v.toStringAsFixed(1)}'),
        slider('Margins', s.horizontalMargin, 0, 64, 32, (v) => set((x) => x.copyWith(horizontalMargin: v)), (v) => v.round().toString()),

        header('Colours'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final p in ReaderPalette.values)
              _PaletteDot(
                palette: p,
                selected: p == s.palette,
                colors: readerColors(s.copyWith(palette: p), appTheme),
                onTap: () => set((x) => x.copyWith(palette: p)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        _ColorTile(label: 'Page colour', color: bg, onTap: () => pickReaderColor(background: true)),
        _ColorTile(label: 'Text colour', color: fg, onTap: () => pickReaderColor(background: false)),

        header('Font'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in fonts)
              Builder(
                builder: (context) {
                  final unlocked = unlocks.readerFont(f);
                  final unlocker = ReaderFonts.rewards[f] == null ? null : achievementById(ReaderFonts.rewards[f]!);
                  return ChoiceChip(
                    avatar: unlocked ? null : const Icon(Icons.lock, size: 16),
                    label: Text(f, style: _fontStyle(f)),
                    selected: s.fontFamily == f,
                    onSelected: unlocked
                        ? (_) => set((x) => x.copyWith(fontFamily: f))
                        : (_) => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Unlock with “${unlocker?.title ?? 'an achievement'}”')),
                          ),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => set(
              (x) => const ReaderSettings().copyWith(
                mode: x.mode,
                fontFamily: x.fontFamily,
                customBackground: x.customBackground,
                customForeground: x.customForeground,
              ),
            ),
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset to defaults'),
          ),
        ),
      ],
    );
  }

  static TextStyle? _fontStyle(String family) {
    try {
      return GoogleFonts.getFont(family);
    } on Exception {
      return null;
    }
  }
}

class _ColorTile extends StatelessWidget {
  const _ColorTile({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text('#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'),
    trailing: Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey.withValues(alpha: 0.6)),
      ),
    ),
    onTap: onTap,
  );
}

class _PaletteDot extends StatelessWidget {
  const _PaletteDot({required this.palette, required this.selected, required this.colors, required this.onTap});

  final ReaderPalette palette;
  final bool selected;
  final (Color, Color) colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors;
    final icon = switch (palette) {
      ReaderPalette.theme => Icons.palette,
      ReaderPalette.custom => Icons.colorize,
      _ => null,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Theme.of(context).colorScheme.primary : Colors.grey.withValues(alpha: 0.5),
            width: selected ? 3 : 1,
          ),
        ),
        child: icon != null ? Icon(icon, color: fg, size: 20) : Text('Aa', style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
