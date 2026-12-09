import 'dart:convert';

import 'package:cycle_list/main.dart';
import 'package:cycle_list/src/loop_controller.dart';
import 'package:cycle_list/src/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<LoopController> pumpApp(WidgetTester tester, {String? data}) async {
  final c = LoopController(MemoryStorage(data));
  await c.load();
  await tester.pumpWidget(LoopNotesApp(controller: c));
  return c;
}

void main() {
  testWidgets('Previous and Next are the same width (VIEW-02)', (tester) async {
    await pumpApp(tester);
    final prev = tester.getSize(find.byKey(const Key('previous')));
    final next = tester.getSize(find.byKey(const Key('next')));
    expect(prev, next);
  });

  testWidgets('note text is selectable and has a copy button (VIEW-09)',
      (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    final c = await pumpApp(tester);
    c.addNote('copy me');
    await tester.pump();
    expect(find.widgetWithText(SelectableText, 'copy me'), findsOneWidget);
    await tester.tap(find.byTooltip('Copy note'));
    await tester.pump();
    expect(copied, ['copy me']);
  });

  testWidgets('deleting a note asks first (VIEW-07)', (tester) async {
    final c = await pumpApp(tester);
    c.addNote('keep me');
    await tester.pump();

    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.activeItem!.notes, hasLength(1));

    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(c.activeItem!.notes, isEmpty);
  });

  testWidgets('deleting an item asks first and Manage shows a count',
      (tester) async {
    final c = await pumpApp(tester,
        data: jsonEncode({
          'items': [
            {'id': 'a', 'title': 'A'},
            {'id': 'b', 'title': 'B'},
          ]
        }));
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.text('2 items'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete item').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete item?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(c.items.map((e) => e.title), ['B']);
    expect(find.text('1 item'), findsOneWidget);
  });

  testWidgets('switch lists from the title (LIST-02)', (tester) async {
    final c = await pumpApp(tester);
    c.createList('Gym');
    c.addItem('Legs');
    await tester.pump();
    expect(find.text('Legs'), findsOneWidget);

    await tester.tap(find.byKey(const Key('list-picker')));
    await tester.pumpAndSettle();
    expect(find.text('2 lists'), findsOneWidget);
    await tester.tap(find.text('My list'));
    await tester.pumpAndSettle();
    expect(c.currentListName, 'My list');
    expect(find.text('Item 1'), findsOneWidget);
  });
}
