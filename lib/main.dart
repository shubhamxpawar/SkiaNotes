import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'core/repositories/notes_repository.dart';
import 'data/repositories/sqlite_notes_repository.dart';
import 'ui/app/workspace.dart';
import 'ui/theme/notes_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    final repository = SqliteNotesRepository.open(
      directory.uri.resolve('notes.db').toFilePath(),
    );
    runApp(LocalNotesApp(repository: repository));
  } catch (_) {
    runApp(
      MaterialApp(
        title: 'local_notes',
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

class LocalNotesApp extends StatelessWidget {
  const LocalNotesApp({required this.repository, super.key});

  final NotesRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'local_notes',
      debugShowCheckedModeBanner: false,
      theme: notesTheme,
      home: Workspace(repository: repository),
    );
  }
}
