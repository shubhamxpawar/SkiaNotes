import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skianotes/data/workspace_database.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('skianotes-workspace-');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test(
    'Linux reuses an existing database and prefers the current path if present',
    () {
      final support = Directory.fromUri(
        root.uri.resolve('dev.skianotes.skianotes/'),
      );
      final previousPath = File.fromUri(
        root.uri.resolve('local_notes/notes.db'),
      )..createSync(recursive: true);
      expect(workspaceDatabaseFile(support, 'linux').path, previousPath.path);

      final previousId = File.fromUri(
        root.uri.resolve('dev.localnotes.local_notes/notes.db'),
      )..createSync(recursive: true);
      expect(workspaceDatabaseFile(support, 'linux').path, previousId.path);

      final current = File.fromUri(support.uri.resolve('notes.db'))
        ..createSync(recursive: true);
      expect(workspaceDatabaseFile(support, 'linux').path, current.path);
    },
  );

  test('Windows uses a renamed directory for fresh notes and opens the old one if it exists', () {
    final support = Directory.fromUri(root.uri.resolve('SkiaNotes/SkiaNotes/'));
    expect(
      workspaceDatabaseFile(support, 'windows').uri,
      support.uri.resolve('notes.db'),
    );

    final previous = File.fromUri(
      root.uri.resolve('dev.localnotes/local_notes/notes.db'),
    )..createSync(recursive: true);
    expect(workspaceDatabaseFile(support, 'windows').path, previous.path);
  });
}
