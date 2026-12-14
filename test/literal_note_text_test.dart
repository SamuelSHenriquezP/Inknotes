import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ink_notes/controllers/notes_controller.dart';
import 'package:ink_notes/controllers/security_controller.dart';
import 'package:ink_notes/controllers/theme_controller.dart';
import 'package:ink_notes/formatters/highlighted_text_controller.dart';
import 'package:ink_notes/models/note_attachment_model.dart';
import 'package:ink_notes/models/note_highlight_model.dart';
import 'package:ink_notes/models/note_history_model.dart';
import 'package:ink_notes/models/note_model.dart';
import 'package:ink_notes/screens/note_editor_screen.dart';
import 'package:ink_notes/widgets/note_card.dart';

void main() {
  test('highlight ranges cannot split an emoji into invalid text spans', () {
    const content = '*🙂*';
    final spans = buildStyledSpans(
      text: content,
      highlights: const [
        NoteHighlightModel(start: 2, end: 3, isBold: true),
        NoteHighlightModel(start: 1, end: 2, isItalic: true),
      ],
    ).cast<TextSpan>();
    expect(spans.map((span) => span.text), ['*', '🙂', '*']);
    expect(spans[1].style?.fontWeight, FontWeight.bold);
    expect(spans[1].style?.fontStyle, FontStyle.italic);
  });

  testWidgets('folder preview and editor preserve literal note text', (
    tester,
  ) async {
    const original = r'* **literal** "quoted" \* 👩🏽‍💻';
    const intermediate = r'* **literal** "quoted" \*';
    const edited = r'* "quoted" \*';
    const restoredTitle = 'Título * anterior';
    const restoredBody = 'Texto * anterior';
    const storageKey = 'ink_notes_notes';
    final now = DateTime.now();
    final note = NoteModel(
      id: 'literal',
      folderId: 'folder',
      title: 'Texto literal',
      content: original,
      createdAt: now,
      updatedAt: now,
      history: [
        NoteHistorySnapshot(
          timestamp: now,
          title: restoredTitle,
          content: restoredBody,
          wordCount: 3,
        ),
      ],
      attachments: [
        NoteAttachmentModel(
          id: 'broken-drawing',
          type: AttachmentType.drawing,
          data: 'invalid base64!',
          createdAt: now,
        ),
      ],
      highlights: const [
        NoteHighlightModel(start: 0, end: 100, isBold: true),
        NoteHighlightModel(start: 100, end: 110, isItalic: true),
      ],
    );
    SharedPreferences.setMockInitialValues({
      storageKey: jsonEncode([note.toMap()]),
    });
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('es_ES', null);
    final notes = NotesController();
    addTearDown(notes.dispose);
    await notes.ready;
    final prefs = await SharedPreferences.getInstance();
    NoteModel savedNote() => NoteModel.fromMap(
      (jsonDecode(prefs.getString(storageKey)!) as List).single
          as Map<String, dynamic>,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: notes),
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider(create: (_) => SecurityController()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: NoteCard(
                note: notes.notes.single,
                isDark: false,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NoteEditorScreen(noteId: note.id),
                  ),
                ),
                onTogglePin: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text(original)).data, original);

    await tester.tap(find.text(original));
    await tester.pumpAndSettle();
    final editor = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(editor).controller.text, original);
    expect(find.text('Dibujo no disponible'), findsOneWidget);
    await tester.enterText(editor, intermediate);
    await tester.pump(const Duration(milliseconds: 350));
    expect(savedNote().content, original);

    await tester.enterText(editor, edited);
    await tester.pump(const Duration(milliseconds: 350));
    expect(savedNote().content, original);
    expect(notes.notes.single.content, edited);
    await tester.pump(const Duration(milliseconds: 150));
    expect(savedNote().content, edited);
    final highlight = savedNote().highlights.single;
    expect(highlight.start, 0);
    expect(highlight.end, edited.length);
    expect(tester.takeException(), isNull);

    final reopened = NotesController();
    addTearDown(reopened.dispose);
    await reopened.ready;
    expect(reopened.notes.single.content, edited);

    final title = find.byType(EditableText).first;
    await tester.enterText(title, 'Título actual');
    await tester.tap(editor);
    await tester.tap(find.byTooltip('Más opciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historial de versiones'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.restore_page_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(title).controller.text, restoredTitle);
    expect(tester.widget<EditableText>(editor).controller.text, restoredBody);

    const finalEdit = r'* Guardado al salir \*';
    await tester.enterText(editor, finalEdit);
    await tester.tap(find.byTooltip('Volver a notas'));
    await tester.pump();
    expect(savedNote().content, finalEdit);
    expect(savedNote().title, restoredTitle);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
