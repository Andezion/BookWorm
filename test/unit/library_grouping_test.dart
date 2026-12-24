import 'package:flutter_test/flutter_test.dart';
import 'package:readstuff/core/database/app_database.dart';
import 'package:readstuff/features/library/library_filter.dart';

Book _book(int id, {String? workKey, String? language, DateTime? opened}) => Book(
  id: id,
  title: 'Book $id',
  author: '',
  genres: '',
  language: language,
  workKey: workKey,
  format: 'epub',
  fileName: '$id.epub',
  fileHash: 'h$id',
  fileSize: 1,
  pageCount: 100,
  progress: 0,
  status: ReadingStatus.notStarted,
  favorite: false,
  addedAt: DateTime(2026, 1, id),
  lastOpenedAt: opened,
  timesRead: 0,
);

void main() {
  test('language editions collapse into one library entry, showing the last one read', () {
    final en = _book(1, workKey: 'known:wizard#1', language: 'en', opened: DateTime(2026, 3, 1));
    final uk = _book(2, workKey: 'known:wizard#1', language: 'uk', opened: DateTime(2026, 3, 5));
    final other = _book(3);
    final noKey = _book(4);
    final shown = onePerWork([en, other, uk, noKey]);
    expect(shown.map((b) => b.id), [2, 3, 4]);
  });
}
