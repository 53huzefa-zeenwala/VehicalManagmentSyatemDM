import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// White cards and fields in both themes (D-090): what is drawn on white must be dark text, also in the dark theme.
void main() {
  for (final (name, theme) in [('light', AppTheme.light()), ('dark', AppTheme.dark())]) {
    testWidgets('$name: a field is white with navy text, its error readable on the page', (tester) async {
      final form = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Form(
              key: form,
              child: WhiteField(
                child: TextFormField(
                  initialValue: 'TEST-1001',
                  decoration: const InputDecoration(labelText: 'Registration'),
                  validator: (_) => 'Already used.',
                ),
              ),
            ),
          ),
        ),
      );
      form.currentState!.validate();
      await tester.pumpAndSettle();

      final decorator = tester.widget<InputDecorator>(find.byType(InputDecorator));
      expect(decorator.decoration.fillColor, Colors.white);
      expect(tester.widget<EditableText>(find.byType(EditableText)).style.color, DmColors.light.text);
      final error = tester.widget<Text>(find.text('Already used.')).style!.color;
      expect(error, name == 'dark' ? DmColors.dark.dText : DmColors.light.dText);
    });

    testWidgets('$name: a card is white and its content reads the light colours', (tester) async {
      late DmColors inside;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: AppCard(
            child: Builder(
              builder: (context) {
                inside = context.dm;
                return const Text('card');
              },
            ),
          ),
        ),
      );

      expect(inside.isDark, isFalse);
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first,
      );
      expect((box.decoration as BoxDecoration).color, Colors.white);
    });
  }

  testWidgets('dark: a dialog opened from a white card follows the page, not the card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: AppCard(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => confirmAction(context, title: 'Delete?', message: 'Sure?', confirmLabel: 'Delete', danger: true),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(tester.element(find.text('Sure?')).dm.isDark, isTrue);
    final delete = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Delete'));
    expect(delete.style!.foregroundColor!.resolve({}), DmColors.dark.dText);
  });

  testWidgets('dark: the cursor in a white field is navy', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark(), home: const Scaffold(body: WhiteField(child: TextField()))),
    );
    expect(tester.widget<EditableText>(find.byType(EditableText)).cursorColor, DmColors.light.primary);
  });
}
