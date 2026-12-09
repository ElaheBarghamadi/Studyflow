import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/database.dart';
import 'package:studyflow/data/repository.dart';

void main() {
  test('export then import restores data into a fresh database', () async {
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.addSubject('Math', 0xFF2F80ED, 120);
    await a.addNote('n', 'body');
    await a.addTask('t', DateTime(2026, 1, 2));
    final json = await a.exportJson();

    final b = Repo(AppDatabase(NativeDatabase.memory()));
    await b.importJson(json);
    expect((await b.db.select(b.db.subjects).get()).single.name, 'Math');
    expect((await b.db.select(b.db.notes).get()).single.body, 'body');
    expect((await b.db.select(b.db.tasks).get()).single.dueDate, DateTime(2026, 1, 2));
  });

  test('invalid backup throws FormatException and writes nothing', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    expect(() => r.importJson('nope'), throwsFormatException);
    expect(() => r.importJson('{"version":2}'), throwsFormatException);
    expect(() => r.importJson('{"version":1,"subjects":[{"id":"x"}]}'),
        throwsFormatException);
    expect(await r.db.select(r.db.subjects).get(), isEmpty);
  });
}
