# ReadStuff

A gamified, offline-first e-book library and reader for Android, built with Flutter 3.50 / Dart 3.14.
Finish books → unlock achievements → unlock themes, fonts and avatar frames. See [plan.md](plan.md) for the full concept.

## Run

```sh
flutter pub get
dart run build_runner build   # regenerates the drift database code
flutter run
flutter test
```

## What works (milestone 1)

| Area | Status |
|---|---|
| Import | Multi-file picker, SHA-256 duplicate detection, background-isolate parsing |
| Formats | EPUB 2/3, FB2 / FB2.ZIP, TXT (UTF-8/UTF-16/CP1251), HTML/XHTML, CBZ, PDF |
| Library | Grid / list / shelf views, search, sort, filters (status, format, genre, series, author, language, collection, favourites), collections |
| Book page | Metadata, description, progress, series link, language editions, metadata editing |
| Series | Auto-grouped from metadata, reading-order drag & drop, progress, related achievements |
| Reader | Paged (real pagination with line-level splitting) or scroll mode, chapters/TOC, bookmarks + notes, font/size/spacing/margins/justify, 6 palettes, position persistence; PDF via PDFium with outline |
| Statistics | Built from reading sessions (idle time excluded): totals, speed, streaks, 14-day chart, heatmap, monthly pages, speed trend, genres, authors, series, records, goals |
| Achievements | 23 achievements in 6 categories incl. series (Harry Potter, Dune), author, genre, streak and hidden ones |
| Profile | Name, photo/emoji avatar, reader level & XP, equipped frame; independent app theme, profile theme and typography |
| Themes | 12 theme packages (palette + fonts + background art + ornaments + shelf style + library name) |
| Backup | JSON export of all library data |

Not yet: MOBI/AZW3/RTF/CBR, text highlighting, backup *import*, Zstandard/encryption (see below).

## Architecture

```
lib/
  core/        database (drift/SQLite), storage, compression, cryptography (hashing)
  domain/      unified book model, metadata, settings, statistics service
  data/        format handlers (parsers) and repositories
  features/    library, reader, statistics, achievements, profile
  themes/      theme engine + built-in theme packages
  app/         providers (Riverpod), router (go_router), app shell
```

* **Format handlers** (`data/parsers`) implement one interface and convert every reflowable format into
  a single `BookDocument` (chapters → heading/paragraph/image/separator blocks with inline styles).
  The reader never knows the source format. PDF stays fixed-layout and is rendered by PDFium.
* **Storage** keeps originals untouched in `books/`, downscaled JPEG covers in `covers/`, and a
  disposable gzip-compressed parsed cache in `cache/` (LRU-trimmed at 300 MB, rebuilt on demand).
  Already-compressed formats (EPUB, PDF, images) are not recompressed. Compression sits behind a
  `CompressionCodec` interface so Zstandard can be benchmarked and dropped in later.
* **Statistics** are always derived from raw `ReadingSessions`, so they can be recomputed; sessions
  survive deleting a book.
* **Achievements** are data (`achievement_catalog.dart`): condition + rewards. Unlocks are permanent.
* **Themes** are complete design packages (`themes/packages/builtin_themes.dart`); equipping one
  restyles every screen. Franchise-inspired themes use generic names and original art.
