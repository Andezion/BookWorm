import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class SettingsRepository {
  SettingsRepository(this.db);

  final AppDatabase db;

  Stream<Map<String, Object?>> watchJson(String key) =>
      (db.select(db.keyValues)..where((k) => k.key.equals(key))).watchSingleOrNull().map(
        (row) => row == null ? <String, Object?>{} : (jsonDecode(row.value) as Map).cast<String, Object?>(),
      );

  Future<Map<String, Object?>> readJson(String key) async {
    final row = await (db.select(db.keyValues)..where((k) => k.key.equals(key))).getSingleOrNull();
    return row == null ? {} : (jsonDecode(row.value) as Map).cast<String, Object?>();
  }

  Future<void> writeJson(String key, Map<String, Object?> value) => db
      .into(db.keyValues)
      .insertOnConflictUpdate(KeyValuesCompanion(key: Value(key), value: Value(jsonEncode(value))));
}
