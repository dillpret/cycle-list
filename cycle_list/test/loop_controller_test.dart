import 'dart:convert';

import 'package:cycle_list/src/loop_controller.dart';
import 'package:cycle_list/src/storage.dart';
import 'package:flutter_test/flutter_test.dart';

Future<LoopController> controllerWith(List<String> titles,
    {int active = 0}) async {
  final storage = MemoryStorage(jsonEncode({
    'activeIndex': active,
    'items': [
      for (final t in titles) {'id': t, 'title': t}
    ],
  }));
  final c = LoopController(storage);
  await c.load();
  return c;
}

String? activeTitle(LoopController c) => c.activeItem?.title;

void main() {
  group('load (APP-03, DATA-07)', () {
    test('seeds three items on first run', () async {
      final c = LoopController(MemoryStorage());
      await c.load();
      expect(c.items.map((e) => e.title), ['Item 1', 'Item 2', 'Item 3']);
      expect(c.recoveredUnreadableAs, isNull);
    });

    test('keeps a copy of unreadable data (KI-06)', () async {
      final storage = MemoryStorage('{not json');
      final c = LoopController(storage);
      await c.load();
      expect(c.recoveredUnreadableAs, isNotNull);
      expect(storage.preserved.values.single, '{not json');
      expect(c.items, hasLength(3));
    });
  });

  group('cycling (VIEW-03, VIEW-04)', () {
    test('next wraps to first', () async {
      final c = await controllerWith(['A', 'B', 'C'], active: 2);
      c.cycleNext();
      expect(activeTitle(c), 'A');
    });

    test('previous wraps to last', () async {
      final c = await controllerWith(['A', 'B', 'C']);
      c.cyclePrevious();
      expect(activeTitle(c), 'C');
    });

    test('saves after cycling (DATA-06)', () async {
      final storage = MemoryStorage();
      final c = LoopController(storage);
      await c.load();
      c.cycleNext();
      await pumpEventQueue();
      expect(jsonDecode(storage.data!)['lists'][0]['activeIndex'], 1);
    });
  });

  group('items (ITEM-02..05)', () {
    test('add appends and ignores blank titles', () async {
      final c = await controllerWith(['A']);
      c.addItem('  B  ');
      c.addItem('   ');
      expect(c.items.map((e) => e.title), ['A', 'B']);
      expect(activeTitle(c), 'A');
    });

    test('adding to an empty loop makes it active', () async {
      final c = await controllerWith([]);
      c.addItem('A');
      expect(activeTitle(c), 'A');
    });

    test('new ids are unique even when added quickly', () async {
      final c = await controllerWith([]);
      for (var i = 0; i < 20; i++) {
        c.addItem('x$i');
      }
      expect(c.items.map((e) => e.id).toSet(), hasLength(20));
    });

    test('rename trims and ignores blank', () async {
      final c = await controllerWith(['A']);
      c.renameItem(0, ' Z ');
      c.renameItem(0, '');
      expect(c.items.single.title, 'Z');
    });

    test('deleting before the active item keeps it active (KI-01)', () async {
      final c = await controllerWith(['A', 'B', 'C', 'D'], active: 2);
      c.removeItem(0);
      expect(activeTitle(c), 'C');
    });

    test('deleting after the active item keeps it active', () async {
      final c = await controllerWith(['A', 'B', 'C'], active: 1);
      c.removeItem(2);
      expect(activeTitle(c), 'B');
    });

    test('deleting the active item moves to the next one', () async {
      final c = await controllerWith(['A', 'B', 'C'], active: 1);
      c.removeItem(1);
      expect(activeTitle(c), 'C');
    });

    test('deleting the active last item wraps to the first', () async {
      final c = await controllerWith(['A', 'B', 'C'], active: 2);
      c.removeItem(2);
      expect(activeTitle(c), 'A');
    });

    test('deleting the only item empties the loop', () async {
      final c = await controllerWith(['A']);
      c.removeItem(0);
      expect(c.activeItem, isNull);
    });

    test('reorder keeps the active item active', () async {
      var c = await controllerWith(['A', 'B', 'C']);
      c.reorderItem(0, 3);
      expect(c.items.map((e) => e.title), ['B', 'C', 'A']);
      expect(activeTitle(c), 'A');

      c = await controllerWith(['A', 'B', 'C'], active: 2);
      c.reorderItem(0, 2);
      expect(c.items.map((e) => e.title), ['B', 'A', 'C']);
      expect(activeTitle(c), 'C');

      c = await controllerWith(['A', 'B', 'C'], active: 1);
      c.reorderItem(2, 0);
      expect(c.items.map((e) => e.title), ['C', 'A', 'B']);
      expect(activeTitle(c), 'B');
    });
  });

  group('notes (VIEW-06, VIEW-07)', () {
    test('newest first, blank ignored, delete by index', () async {
      final c = await controllerWith(['A']);
      c.addNote('first');
      c.addNote(' second ');
      c.addNote('  ');
      expect(c.activeItem!.notes.map((n) => n.text), ['second', 'first']);
      c.deleteNote(0);
      expect(c.activeItem!.notes.map((n) => n.text), ['first']);
    });
  });

  group('import (IO-05, IO-06)', () {
    test('round trip through export', () async {
      final a = await controllerWith(['A', 'B'], active: 1);
      a.addNote('hello');
      final b = await controllerWith(['X']);
      await b.replaceAll(LoopController.parse(a.exportJson()));
      expect(b.exportJson(), a.exportJson());
    });

    test('rejects non-object JSON', () {
      expect(() => LoopController.parse('[]'), throwsFormatException);
      expect(() => LoopController.parse('nope'), throwsFormatException);
    });
  });

  group('lists (LIST-*)', () {
    test('seed has one list', () async {
      final c = LoopController(MemoryStorage());
      await c.load();
      expect(c.lists.single.name, 'My list');
    });

    test('create selects the new empty list; each list keeps its own state',
        () async {
      final c = await controllerWith(['A', 'B'], active: 1);
      final first = c.currentList!.id;
      c.createList('  Gym  ');
      c.createList(' ');
      expect(c.lists.map((l) => l.name), ['My list', 'Gym']);
      expect(c.currentListName, 'Gym');
      expect(c.items, isEmpty);
      c.addItem('Legs');
      c.selectList(first);
      expect(activeTitle(c), 'B');
    });

    test('rename', () async {
      final c = await controllerWith(['A']);
      c.renameList(c.currentList!.id, ' Friends ');
      c.renameList(c.currentList!.id, '');
      expect(c.currentListName, 'Friends');
    });

    test('delete selects a neighbour, never the last list', () async {
      final c = await controllerWith(['A']);
      final only = c.currentList!.id;
      c.deleteList(only);
      expect(c.lists, hasLength(1));
      c.createList('Two');
      c.createList('Three');
      final two = c.lists[1].id;
      c.selectList(two);
      c.deleteList(two);
      expect(c.lists.map((l) => l.name), ['My list', 'Three']);
      expect(c.currentListName, 'Three');
      c.deleteList(c.currentList!.id);
      expect(c.currentListName, 'My list');
    });

    test('reorder lists', () async {
      final c = await controllerWith([]);
      c.createList('B');
      c.createList('C');
      c.reorderList(2, 0);
      expect(c.lists.map((l) => l.name), ['C', 'My list', 'B']);
      expect(c.currentListName, 'C');
    });

    test('selected list is saved', () async {
      final storage = MemoryStorage();
      final c = LoopController(storage);
      await c.load();
      c.createList('Two');
      await pumpEventQueue();
      final reloaded = LoopController(storage);
      await reloaded.load();
      expect(reloaded.currentListName, 'Two');
    });

    test('import as new lists keeps existing ones (IO-07)', () async {
      final c = await controllerWith(['A']);
      final other = await controllerWith(['X', 'Y']);
      other.renameList(other.currentList!.id, 'Imported');
      await c.addLists(LoopController.parse(other.exportJson()));
      expect(c.lists.map((l) => l.name), ['My list', 'Imported']);
      expect(c.lists.map((l) => l.id).toSet(), hasLength(2));
      expect(c.currentListName, 'Imported');
      expect(c.items.map((e) => e.title), ['X', 'Y']);
    });
  });
}
