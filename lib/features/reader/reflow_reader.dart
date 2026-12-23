import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../core/storage/book_storage.dart';
import '../../domain/models/book_document.dart';
import '../../domain/models/settings.dart';
import 'block_style.dart';
import 'paginator.dart';
import 'reader_panels.dart';

typedef PositionCallback = void Function(double progress, Map<String, Object?> position);

class ReflowReaderView extends ConsumerStatefulWidget {
  const ReflowReaderView({
    super.key,
    required this.book,
    required this.cached,
    required this.initialChapter,
    required this.initialOffset,
    required this.onPosition,
    required this.onFinished,
  });

  final Book book;
  final CachedDocument cached;
  final int initialChapter;
  final int initialOffset;
  final PositionCallback onPosition;
  final Future<void> Function() onFinished;

  @override
  ConsumerState<ReflowReaderView> createState() => _ReflowReaderViewState();
}

class _ReflowReaderViewState extends ConsumerState<ReflowReaderView> {
  BookDocument get _doc => widget.cached.document;

  late int _chapter = widget.initialChapter.clamp(0, _doc.chapters.length - 1);

  late int? _pendingOffset = widget.initialOffset;
  String? _lastLayoutKey;
  ReaderMode? _lastMode;

  int _offset = 0;
  int _page = 0;
  bool _toLastPage = false;
  int _direction = 1;
  bool _chrome = false;
  bool _finished = false;
  String? _lastReported;

  final _scroll = ScrollController();
  final _pageCache = <String, List<PageSlice>>{};
  final _fontsReady = <String>{};

  late final List<int> _charsBefore = () {
    final list = <int>[];
    var sum = 0;
    for (final c in _doc.chapters) {
      list.add(sum);
      sum += c.charCount;
    }
    return list;
  }();
  late final int _total = _doc.totalChars.clamp(1, 1 << 62);

  @override
  void initState() {
    super.initState();
    _finished = widget.book.status == ReadingStatus.finished;
    _scroll.addListener(_onScroll);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _scroll.dispose();
    super.dispose();
  }

  void _ensureFont(String family, FontWeight weight, bool italic) {
    final key = '$family|${weight.value}|$italic';
    if (_fontsReady.contains(key)) return;
    _fontsReady.add(key);
    try {
      GoogleFonts.getFont(family, fontWeight: weight, fontStyle: italic ? FontStyle.italic : FontStyle.normal);
      GoogleFonts.pendingFonts().then((_) {
        if (mounted) {
          setState(() {
            _pageCache.clear();
            _pendingOffset ??= _offset;
          });
        }
      }, onError: (_) {});
    } on Exception {
      // Ignore: font not found
    }
  }

  void _report({bool atEnd = false}) {
    final progress = atEnd ? 1.0 : ((_charsBefore[_chapter] + _offset) / _total).clamp(0.0, 1.0);
    final key = '$_chapter:$_offset:$atEnd';
    if (key == _lastReported) return;
    _lastReported = key;
    widget.onPosition(progress, {'c': _chapter, 'o': _offset});
  }

  void _onScroll() {
    if (!_scroll.hasClients || _pendingOffset != null) return;
    final max = _scroll.position.maxScrollExtent;
    final fraction = max <= 0 ? 1.0 : (_scroll.offset / max).clamp(0.0, 1.0);
    _offset = (fraction * _doc.chapters[_chapter].charCount).round();
    final atEnd = _chapter == _doc.chapters.length - 1 && fraction >= 0.999;
    _report(atEnd: atEnd);
  }

  void _goToChapter(int chapter, {int offset = 0, bool last = false}) {
    setState(() {
      _direction = chapter >= _chapter ? 1 : -1;
      _chapter = chapter.clamp(0, _doc.chapters.length - 1);
      _pendingOffset = last ? null : offset;
      _toLastPage = last;
      _page = 0;
    });
  }

  void _next(List<PageSlice> pages) {
    if (_page < pages.length - 1) {
      setState(() {
        _direction = 1;
        _page++;
      });
    } else if (_chapter < _doc.chapters.length - 1) {
      _goToChapter(_chapter + 1);
    } else if (!_finished) {
      _askFinish();
    }
  }

  void _prev() {
    if (_page > 0) {
      setState(() {
        _direction = -1;
        _page--;
      });
    } else if (_chapter > 0) {
      _goToChapter(_chapter - 1, last: true);
    }
  }

  Future<void> _askFinish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('The End'),
        content: Text('Mark “${widget.book.title}” as finished?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Finished!')),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _finished = true);
      await widget.onFinished();
    }
  }

  Future<void> _addBookmark(String snippet) async {
    final chapter = _doc.chapters[_chapter];
    await ref
        .read(readingRepositoryProvider)
        .addBookmark(
          bookId: widget.book.id,
          position: '{"c":$_chapter,"o":$_offset}',
          progress: (_charsBefore[_chapter] + _offset) / _total,
          label: chapter.title,
          note: snippet.isEmpty ? null : snippet,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bookmark added'), duration: Duration(seconds: 1)));
    }
  }

  Future<void> _openContents() async {
    final target = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ContentsSheet(
        bookId: widget.book.id,
        chapters: [for (final c in _doc.chapters) c.title],
        currentChapter: _chapter,
      ),
    );
    if (target != null) _goToChapter(target.$1, offset: target.$2);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    final appTheme = ref.watch(appThemeProvider);
    final (bg, fg) = readerColors(settings, appTheme);
    _ensureFont(settings.fontFamily, ReaderStyle.weightFrom(settings.fontWeight), settings.italic);

    final style = ReaderStyle(
      settings: settings,
      foreground: fg,
      accent: appTheme.primary,
      textScaler: MediaQuery.textScalerOf(context),
    );
    final chapter = _doc.chapters[_chapter];
    if (_lastMode != null && _lastMode != settings.mode) _pendingOffset ??= _offset;
    _lastMode = settings.mode;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: settings.mode == ReaderMode.paged
                  ? _buildPaged(chapter, style, settings, fg)
                  : _buildScroll(chapter, style, settings, fg),
            ),
            if (_chrome)
              ReaderChrome(
                title: widget.book.title,
                subtitle: chapter.title,
                chapterIndex: _chapter,
                chapterCount: _doc.chapters.length,
                progress: (_charsBefore[_chapter] + _offset) / _total,
                onClose: () => Navigator.of(context).maybePop(),
                onContents: _openContents,
                onBookmark: () => _addBookmark(_currentSnippet(chapter)),
                onSettings: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const ReaderSettingsSheet(),
                ),
                onChapter: (c) => _goToChapter(c),
                onFinish: _finished ? null : _askFinish,
                onDismiss: () => setState(() => _chrome = false),
              ),
          ],
        ),
      ),
    );
  }

  String _currentSnippet(DocChapter chapter) {
    var acc = 0;
    for (final b in chapter.blocks) {
      if (acc + b.weight > _offset && b is ParagraphBlock) {
        final text = b.plainText;
        final start = (_offset - acc).clamp(0, text.length);
        final s = text.substring(start).trim();
        return s.length > 80 ? '${s.substring(0, 80)}…' : s;
      }
      acc += b.weight;
    }
    return '';
  }

  Widget _buildPaged(DocChapter chapter, ReaderStyle style, ReaderSettings settings, Color fg) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = settings.horizontalMargin;
        final size = Size(constraints.maxWidth - margin * 2, constraints.maxHeight - 28 - 36);
        final layoutKey = '${size.width.round()}x${size.height.round()}|${settings.toJson()}';
        final pages = _pageCache.putIfAbsent('$_chapter|$layoutKey', () => paginateChapter(chapter, size, style));
        final layoutChanged = _lastLayoutKey != null && _lastLayoutKey != layoutKey;
        _lastLayoutKey = layoutKey;

        if (_toLastPage) {
          _page = pages.length - 1;
          _toLastPage = false;
        } else if (_pendingOffset != null) {
          _page = pageForOffset(pages, _pendingOffset!);
          _pendingOffset = null;
        } else if (layoutChanged) {
          _page = pageForOffset(pages, _offset);
        }
        _page = _page.clamp(0, pages.length - 1);
        final page = pages[_page];
        _offset = page.startOffset;
        final atEnd = _chapter == _doc.chapters.length - 1 && _page == pages.length - 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _report(atEnd: atEnd);
        });

        final percent = (((_charsBefore[_chapter] + _offset) / _total) * 100).clamp(0, 100);
        final caption = Theme.of(context).textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.55));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final x = d.localPosition.dx / constraints.maxWidth;
            if (_chrome) {
              setState(() => _chrome = false);
            } else if (x < 0.28) {
              _prev();
            } else if (x > 0.72) {
              _next(pages);
            } else {
              setState(() => _chrome = true);
            }
          },
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -150) _next(pages);
            if (v > 150) _prev();
          },
          child: Column(
            children: [
              SizedBox(
                height: 28,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: caption),
                  ),
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    transitionBuilder: (child, anim) {
                      final incoming = child.key == ValueKey('$_chapter-$_page');
                      final dx = (incoming ? 1.0 : -1.0) * _direction * 0.25;
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: Padding(
                      key: ValueKey('$_chapter-$_page'),
                      padding: EdgeInsets.symmetric(horizontal: margin),
                      child: _PageContent(page: page, style: style, resources: widget.cached.resourceFiles),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: Row(
                    children: [
                      Text('${_page + 1} / ${pages.length}', style: caption),
                      const Spacer(),
                      if (atEnd && !_finished)
                        TextButton(onPressed: _askFinish, child: const Text('Finish book'))
                      else
                        Text('${percent.toStringAsFixed(1)}%', style: caption),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScroll(DocChapter chapter, ReaderStyle style, ReaderSettings settings, Color fg) {
    if (_pendingOffset != null) {
      final target = _pendingOffset!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final max = _scroll.position.maxScrollExtent;
        final fraction = chapter.charCount == 0 ? 0.0 : target / chapter.charCount;
        _scroll.jumpTo((fraction * max).clamp(0, max));
        _pendingOffset = null;
        _onScroll();
      });
    }
    final isLast = _chapter == _doc.chapters.length - 1;
    return GestureDetector(
      onTap: () => setState(() => _chrome = !_chrome),
      child: SingleChildScrollView(
        key: ValueKey('scroll-$_chapter'),
        controller: _scroll,
        padding: EdgeInsets.symmetric(horizontal: settings.horizontalMargin, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_chapter > 0)
              TextButton.icon(
                onPressed: () => _goToChapter(_chapter - 1, offset: 1 << 30),
                icon: const Icon(Icons.keyboard_arrow_up),
                label: Text(_doc.chapters[_chapter - 1].title, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            for (final b in chapter.blocks)
              if (b is ImageBlock)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _ResourceImage(path: widget.cached.resourceFiles[b.resourceId]),
                )
              else
                BlockText(block: b, style: style),
            const SizedBox(height: 24),
            if (!isLast)
              FilledButton.tonalIcon(
                onPressed: () => _goToChapter(_chapter + 1),
                icon: const Icon(Icons.keyboard_arrow_down),
                label: Text('Next: ${_doc.chapters[_chapter + 1].title}', maxLines: 1, overflow: TextOverflow.ellipsis),
              )
            else if (!_finished)
              FilledButton.icon(onPressed: _askFinish, icon: const Icon(Icons.emoji_events), label: const Text('Finish book'))
            else
              Center(child: Text('— The End —', style: style.base)),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

class _PageContent extends StatelessWidget {
  const _PageContent({required this.page, required this.style, required this.resources});

  final PageSlice page;
  final ReaderStyle style;
  final Map<String, String> resources;

  @override
  Widget build(BuildContext context) {
    if (page.isImagePage) {
      final block = page.blocks.first as ImageBlock;
      return Center(child: _ResourceImage(path: resources[block.resourceId]));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final b in page.blocks) BlockText(block: b, style: style)],
    );
  }
}

class _ResourceImage extends StatelessWidget {
  const _ResourceImage({required this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    if (path == null) return const SizedBox.shrink();
    return Image.file(
      File(path!),
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 48),
    );
  }
}
