import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../themes/engine/themed_background.dart';

class EditBookScreen extends ConsumerStatefulWidget {
  const EditBookScreen({super.key, required this.bookId});

  final int bookId;

  @override
  ConsumerState<EditBookScreen> createState() => _EditBookScreenState();
}

class _EditBookScreenState extends ConsumerState<EditBookScreen> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  Book? _book;

  TextEditingController _ctl(String key, String? value) => _c.putIfAbsent(key, () => TextEditingController(text: value ?? ''));

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _val(String key) {
    final v = _c[key]!.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await ref
        .read(libraryRepositoryProvider)
        .updateBook(
          widget.bookId,
          BooksCompanion(
            title: Value(_val('title')!),
            author: Value(_val('author') ?? ''),
            year: Value(int.tryParse(_val('year') ?? '')),
            genres: Value(_val('genres') ?? ''),
            language: Value(_val('language')?.toLowerCase()),
            seriesName: Value(_val('series')),
            seriesIndex: Value(double.tryParse((_val('index') ?? '').replaceAll(',', '.'))),
            description: Value(_val('description')),
          ),
        );
    await ref.read(achievementServiceProvider).check();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    _book ??= ref.watch(bookProvider(widget.bookId)).value;
    final b = _book;
    if (b == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));

    Widget field(String key, String label, String? value, {int lines = 1, TextInputType? type, bool required = false, String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            controller: _ctl(key, value),
            maxLines: lines,
            keyboardType: type,
            decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
            validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
          ),
        );

    return AmbientScaffold(
      appBar: AppBar(
        title: const Text('Edit details'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            field('title', 'Title', b.title, required: true),
            field('author', 'Author(s)', b.author, hint: 'Comma separated'),
            Row(
              children: [
                Expanded(child: field('year', 'Year', b.year?.toString(), type: TextInputType.number)),
                const SizedBox(width: 12),
                Expanded(child: field('language', 'Language code', b.language, hint: 'en, ru, de…')),
              ],
            ),
            field('genres', 'Genres', b.genres, hint: 'Fantasy, Science Fiction'),
            Row(
              children: [
                Expanded(flex: 3, child: field('series', 'Series', b.seriesName, hint: 'e.g. Harry Potter')),
                const SizedBox(width: 12),
                Expanded(
                  flex: 1,
                  child: field(
                    'index',
                    '#',
                    b.seriesIndex == null ? null : (b.seriesIndex! % 1 == 0 ? '${b.seriesIndex!.round()}' : '${b.seriesIndex}'),
                    type: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            field('description', 'Description', b.description, lines: 6),
          ],
        ),
      ),
    );
  }
}
