import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/book_document.dart';
import '../../domain/models/settings.dart';
import '../../themes/engine/themed_background.dart';
import '../reader/block_style.dart';
import '../reader/reader_panels.dart';

class ReaderAppearanceScreen extends ConsumerWidget {
  const ReaderAppearanceScreen({super.key});

  static final _sample = <DocBlock>[
    const HeadingBlock('Chapter One', level: 2),
    ParagraphBlock([
      const InlineRun('It was a bright cold day in April, and the reader opened a new book. '),
      const InlineRun('Every page', italic: true),
      const InlineRun(' looked exactly the way they wanted it to look — '),
      const InlineRun('size, weight and colour', bold: true),
      const InlineRun(' included.'),
    ]),
    ParagraphBlock.text('— Шрифт, интервалы и цвета применяются сразу, — сказал он и перевернул страницу.'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    final (bg, fg) = readerColors(s, ref.watch(appThemeProvider));
    final style = ReaderStyle(
      settings: s,
      foreground: fg,
      accent: Theme.of(context).colorScheme.primary,
      textScaler: MediaQuery.textScalerOf(context),
    );
    return AmbientScaffold(
      appBar: AppBar(title: const Text('Reading appearance')),
      body: Column(
        children: [
          Container(
            height: 230,
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: s.horizontalMargin, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final b in _sample) BlockText(block: b, style: style)],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: const [ReaderSettingsControls()],
            ),
          ),
        ],
      ),
    );
  }
}
