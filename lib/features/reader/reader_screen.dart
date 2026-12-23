import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../core/storage/book_storage.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/reading_repository.dart';
import '../../domain/models/book_metadata.dart';
import '../achievements/achievement_service.dart';
import 'pdf_reader.dart';
import 'reflow_reader.dart';

class SessionTracker {
  SessionTracker({required this.bookId, required this.pageCount, required this.reading, required double progress})
    : _startProgress = progress,
      _progress = progress;

  final int bookId;
  final int pageCount;
  final ReadingRepository reading;

  static const idleLimit = Duration(minutes: 3);
  static const minDuration = Duration(seconds: 20);

  DateTime _start = DateTime.now();
  DateTime _lastActivity = DateTime.now();
  double _startProgress;
  double _progress;

  void update(double progress) {
    final now = DateTime.now();
    if (now.difference(_lastActivity) > idleLimit) {
      unawaited(commit());
      _start = now;
      _startProgress = _progress;
    }
    _progress = progress;
    _lastActivity = now;
  }

  Future<bool> commit() async {
    final end = _lastActivity.add(const Duration(seconds: 30)).isBefore(DateTime.now())
        ? _lastActivity.add(const Duration(seconds: 30))
        : DateTime.now();
    final duration = end.difference(_start);
    final pages = ((_progress - _startProgress) * pageCount).round().clamp(0, pageCount);
    final start = _start;
    final startProgress = _startProgress;
    _start = DateTime.now();
    _lastActivity = _start;
    _startProgress = _progress;
    if (duration < minDuration && pages == 0) return false;
    await reading.addSession(
      bookId: bookId,
      startedAt: start,
      endedAt: end,
      startProgress: startProgress,
      endProgress: _progress,
      pagesRead: pages,
    );
    return true;
  }

  void restart() {
    _start = DateTime.now();
    _lastActivity = _start;
    _startProgress = _progress;
  }
}

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.bookId});

  final int bookId;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> with WidgetsBindingObserver {
  late final LibraryRepository _library;
  late final ReadingRepository _reading;
  late final AchievementService _achievements;
  late final BookStorage _storage;

  Book? _book;
  CachedDocument? _document;
  Object? _error;
  SessionTracker? _tracker;
  Timer? _saveTimer;
  (double, String)? _pendingSave;

  @override
  void initState() {
    super.initState();
    _library = ref.read(libraryRepositoryProvider);
    _reading = ref.read(readingRepositoryProvider);
    _achievements = ref.read(achievementServiceProvider);
    _storage = ref.read(storageProvider);
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      final book = await _library.getBook(widget.bookId);
      if (book == null) throw StateError('Book not found');
      final format = BookFormat.tryParse(book.format) ?? BookFormat.txt;
      CachedDocument? doc;
      if (format.reflowable) doc = await _storage.loadDocument(book.fileHash, book.fileName, format);
      if (book.status == ReadingStatus.notStarted) {
        await _library.updateBook(book.id, const BooksCompanion(status: Value(ReadingStatus.reading)));
      }
      if (!mounted) return;
      setState(() {
        _book = book;
        _document = doc;
        _tracker = SessionTracker(
          bookId: book.id,
          pageCount: book.pageCount,
          reading: _reading,
          progress: book.progress,
        );
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _onPosition(double progress, Map<String, Object?> position) {
    _tracker?.update(progress);
    _pendingSave = (progress, jsonEncode(position));
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _flushSave);
  }

  Future<void> _flushSave() async {
    final pending = _pendingSave;
    final book = _book;
    if (pending == null || book == null) return;
    _pendingSave = null;
    await _library.saveProgress(book.id, progress: pending.$1, position: pending.$2);
  }

  Future<void> _markFinished() async {
    final book = _book;
    if (book == null) return;
    _tracker?.update(1);
    await _flushSave();
    await _tracker?.commit();
    await _library.setStatus(book.id, ReadingStatus.finished);
    await _achievements.check();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('“${book.title}” finished! 🎉')));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _saveTimer?.cancel();
      unawaited(_flushSave());
      unawaited(_tracker?.commit().then((saved) => saved ? _achievements.check() : null));
    } else if (state == AppLifecycleState.resumed) {
      _tracker?.restart();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    unawaited(_flushSave());
    unawaited(_tracker?.commit().then((saved) => saved ? _achievements.check() : null));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not open this book:\n$_error')),
        ),
      );
    }
    final book = _book;
    if (book == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final position = book.position == null ? <String, Object?>{} : (jsonDecode(book.position!) as Map).cast<String, Object?>();

    if (book.format == BookFormat.pdf.name) {
      return PdfReaderView(
        book: book,
        path: _storage.bookFile(book.fileName).path,
        initialPage: (position['p'] as int?) ?? 1,
        onPosition: _onPosition,
        onFinished: _markFinished,
      );
    }
    return ReflowReaderView(
      book: book,
      cached: _document!,
      initialChapter: (position['c'] as int?) ?? 0,
      initialOffset: (position['o'] as int?) ?? 0,
      onPosition: _onPosition,
      onFinished: _markFinished,
    );
  }
}
