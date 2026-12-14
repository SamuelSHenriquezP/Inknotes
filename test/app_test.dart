import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ink_notes/controllers/notes_controller.dart';
import 'package:ink_notes/controllers/security_controller.dart';
import 'package:ink_notes/controllers/theme_controller.dart';
import 'package:ink_notes/main.dart';
import 'package:ink_notes/screens/options_screen.dart';

void main() {
  testWidgets('InkNotesApp startup smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('es_ES', null);

    await tester.pumpWidget(const InkNotesApp());
    await tester.pumpAndSettle();

    expect(find.text('inkNotes'), findsOneWidget);
  });

  testWidgets('options tabs center their labels and use the full tap area', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ink_notes_notes': '[]'});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider(create: (_) => SecurityController()),
          ChangeNotifierProvider(create: (_) => NotesController()),
        ],
        child: const MaterialApp(home: OptionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final selector = find.byWidgetPredicate(
      (widget) =>
          widget is Stack && widget.children.firstOrNull is AnimatedAlign,
    );
    final bounds = tester.getRect(selector);
    final appearance = tester.getCenter(find.text('Apariencia'));
    final security = tester.getCenter(find.text('Seguridad'));
    expect(appearance.dy, closeTo(bounds.center.dy, 0.5));
    expect(security.dy, closeTo(bounds.center.dy, 0.5));
    expect(
      tester.getCenter(find.byIcon(Icons.palette_outlined).first).dy,
      closeTo(bounds.center.dy, 0.5),
    );

    await tester.tapAt(Offset(security.dx, bounds.bottom - 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('options_security')), findsOneWidget);
  });
}
