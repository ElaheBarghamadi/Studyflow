import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/database.dart';

void main() {
  test('database creates and stores a subject', () async {
    final db = AppDatabase(NativeDatabase.memory());
    await db.into(db.subjects).insert(SubjectsCompanion.insert(name: 'Math'));
    expect((await db.select(db.subjects).get()).single.name, 'Math');
    await db.close();
  });
}
