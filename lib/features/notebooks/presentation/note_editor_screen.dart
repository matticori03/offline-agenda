import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'note_editor_pane.dart';

/// Standalone full-screen view wrapping [NoteEditorPane] for narrow screens or deep-links.
class NoteEditorScreen extends ConsumerWidget {
  const NoteEditorScreen({
    super.key,
    required this.noteId,
  });

  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nota'),
      ),
      body: SafeArea(
        child: NoteEditorPane(
          noteId: noteId,
          embedded: false,
          onDeleted: () {
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ),
    );
  }
}
