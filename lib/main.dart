import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'core/repositories/notes_repository.dart';
import 'data/repositories/sqlite_notes_repository.dart';
import 'data/workspace_database.dart';
import 'ui/app/workspace.dart';
import 'ui/theme/notes_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    final repository = SqliteNotesRepository.open(
      workspaceDatabaseFile(directory, Platform.operatingSystem).path,
    );
    runApp(SkiaNotesApp(repository: repository));
  } catch (_) {
    runApp(
      MaterialApp(
        title: 'SkiaNotes',
        theme: notesTheme,
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Could not open the local workspace. Check that its application '
                'data folder is writable and that no other copy is using it.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SkiaNotesApp extends StatelessWidget {
  const SkiaNotesApp({required this.repository, super.key});

  final NotesRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SkiaNotes',
      debugShowCheckedModeBanner: false,
      theme: notesTheme,
      home: Workspace(repository: repository),
    );
  }
}
