import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import 'reader_panels.dart';
import 'reflow_reader.dart';

class PdfReaderView extends ConsumerStatefulWidget {
  const PdfReaderView({
    super.key,
    required this.book,
    required this.path,
    required this.initialPage,
    required this.onPosition,
    required this.onFinished,
  });

  final Book book;
  final String path;
  final int initialPage;
  final PositionCallback onPosition;
  final Future<void> Function() onFinished;

  @override
  ConsumerState<PdfReaderView> createState() => _PdfReaderViewState();
}

class _PdfReaderViewState extends ConsumerState<PdfReaderView> {
  final _controller = PdfViewerController();
  late int _page = widget.initialPage;
  late int _count = widget.book.pageCount;
  bool _chrome = true;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _finished = widget.book.status == ReadingStatus.finished;
  }

  void _onPage(int? page) {
    if (page == null) return;
    setState(() => _page = page);
    final progress = _count <= 1 ? 1.0 : (page - 1) / (_count - 1);
    widget.onPosition(progress, {'p': page});
  }

  Future<void> _finish() async {
    setState(() => _finished = true);
    await widget.onFinished();
  }

  Future<void> _contents() async {
    final outline = await _controller.document.loadOutline();
    if (!mounted) return;
    final flat = <(int, String, int)>[];
    void walk(List<PdfOutlineNode> nodes, int depth) {
      for (final n in nodes) {
        final page = n.dest?.pageNumber;
        if (page != null) flat.add((page, n.title, depth));
        walk(n.children, depth + 1);
      }
    }

    walk(outline, 0);
    final target = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => flat.isEmpty
          ? ContentsSheet(
              bookId: widget.book.id,
              chapters: [for (var i = 1; i <= _count; i++) 'Page $i'],
              currentChapter: _page - 1,
            )
          : DraggableScrollableSheet(
              expand: false,
              builder: (ctx, scroll) => ListView(
                controller: scroll,
                children: [
                  for (final (page, title, depth) in flat)
                    ListTile(
                      contentPadding: EdgeInsets.only(left: 16.0 + depth * 16, right: 16),
                      title: Text(title),
                      trailing: Text('$page'),
                      onTap: () => Navigator.pop(ctx, (page - 1, 0)),
                    ),
                ],
              ),
            ),
    );
    if (target != null) await _controller.goToPage(pageNumber: target.$1 + 1);
  }

  Future<void> _bookmark() async {
    await ref
        .read(readingRepositoryProvider)
        .addBookmark(
          bookId: widget.book.id,
          position: '{"p":$_page}',
          progress: _count == 0 ? 0 : _page / _count,
          label: 'Page $_page',
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bookmark added'), duration: Duration(seconds: 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF3C3C3C),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: PdfViewer.file(
                widget.path,
                controller: _controller,
                initialPageNumber: widget.initialPage,
                params: PdfViewerParams(
                  backgroundColor: const Color(0xFF3C3C3C),
                  onPageChanged: _onPage,
                  onViewerReady: (doc, _) => setState(() => _count = doc.pages.length),
                  onGeneralTap: (context, controller, details) {
                    if (details.type == PdfViewerGeneralTapType.tap) setState(() => _chrome = !_chrome);
                    return true;
                  },
                ),
              ),
            ),
            if (_chrome)
              ReaderChrome(
                title: widget.book.title,
                subtitle: 'Page $_page of $_count',
                chapterIndex: _page - 1,
                chapterCount: _count,
                pageLabel: 'Page $_page of $_count',
                progress: _count <= 1 ? 1 : (_page - 1) / (_count - 1),
                onClose: () => Navigator.of(context).maybePop(),
                onContents: _contents,
                onBookmark: _bookmark,
                onChapter: (p) => _controller.goToPage(pageNumber: p + 1),
                onFinish: _finished ? null : _finish,
                onDismiss: () => setState(() => _chrome = false),
              ),
          ],
        ),
      ),
    );
  }
}
