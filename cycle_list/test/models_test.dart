import 'dart:convert';

import 'package:cycle_list/src/format.dart';
import 'package:cycle_list/src/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> v2(List<Map<String, dynamic>> lists, {String? active}) => {
      'version': 2,
      if (active != null) 'activeListId': active,
      'lists': lists,
    };

void main() {
  group('AppData.fromJson (DATA-04)', () {
    test('reads v1 documents (with or without version) as one list (DATA-11)',
        () {
      for (final extra in [
        <String, dynamic>{},
        {'version': 1}
      ]) {
        final data = AppData.fromJson({
          ...extra,
          'activeIndex': 1,
          'items': [
            {'id': 'a', 'title': 'A'},
            {
              'id': 'b',
              'title': 'B',
              'notes': [
                {'text': 'hi', 'timestamp': '2025-02-10T20:40:32.000'}
              ]
            },
          ],
        });
        final list = data.lists.single;
        expect(list.name, 'My list');
        expect(data.activeList, list);
        expect(list.items.map((e) => e.title), ['A', 'B']);
        expect(list.activeIndex, 1);
        expect(list.items[1].notes.single.text, 'hi');
      }
    });

    test('reads v2 documents', () {
      final data = AppData.fromJson(v2([
        {'id': 'l1', 'name': 'One', 'items': []},
        {
          'id': 'l2',
          'name': 'Two',
          'activeIndex': 0,
          'items': [
            {'id': 'a', 'title': 'A'}
          ]
        },
      ], active: 'l2'));
      expect(data.lists.map((l) => l.name), ['One', 'Two']);
      expect(data.activeList!.name, 'Two');
    });

    test('unknown activeListId falls back to the first list', () {
      final data = AppData.fromJson(v2([
        {'id': 'l1', 'name': 'One', 'items': []},
      ], active: 'nope'));
      expect(data.activeListId, 'l1');
    });

    test('writes the schema version (DATA-09)', () {
      expect(AppData.seed().toJson()['version'], 2);
    });

    test('rejects newer versions and v2 without lists', () {
      expect(() => AppData.fromJson({'version': 99, 'items': []}),
          throwsFormatException);
      expect(() => AppData.fromJson({'version': 2, 'lists': []}),
          throwsFormatException);
    });

    test('rejects missing required fields', () {
      expect(() => AppData.fromJson({}), throwsFormatException);
      expect(
          () => AppData.fromJson({
                'items': [
                  {'id': 'a'}
                ]
              }),
          throwsFormatException);
      expect(
          () => AppData.fromJson(v2([
                {'id': 'l1', 'items': []}
              ])),
          throwsFormatException);
    });

    test('resets out-of-range activeIndex (DATA-08, KI-07)', () {
      for (final bad in [-1, 2, 99]) {
        final data = AppData.fromJson({
          'activeIndex': bad,
          'items': [
            {'id': 'a', 'title': 'A'},
            {'id': 'b', 'title': 'B'},
          ],
        });
        expect(data.lists.single.activeIndex, 0, reason: 'activeIndex $bad');
      }
    });

    test('makes duplicate item and list ids unique (DATA-10, KI-11)', () {
      final data = AppData.fromJson(v2([
        {
          'id': 'l',
          'name': 'One',
          'items': [
            {'id': 'x', 'title': 'A'},
            {'id': 'x', 'title': 'B'},
            {'id': 'x', 'title': 'C'},
          ]
        },
        {'id': 'l', 'name': 'Two', 'items': []},
      ]));
      expect(data.lists.first.items.map((e) => e.id).toSet(), hasLength(3));
      expect(data.lists.first.items.first.id, 'x');
      expect(data.lists.map((l) => l.id).toSet(), hasLength(2));
    });

    test('round trips', () {
      final original = AppData(lists: [
        LoopList(id: 'l1', name: 'One', items: [ListItem(id: '1', title: 'A')]),
        LoopList(id: 'l2', name: 'Two', activeIndex: 1, items: [
          ListItem(id: '1', title: 'A'),
          ListItem(id: '2', title: 'B', notes: [
            Note(text: 'line 1\nline 2', timestamp: DateTime(2025, 1, 2, 3, 4)),
          ]),
        ]),
      ], activeListId: 'l2');
      final copy = AppData.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(copy.toJson()), jsonEncode(original.toJson()));
    });
  });

  group('formatting', () {
    test('timestamps have no seconds (VIEW-05, KI-08)', () {
      expect(formatTimestamp(DateTime(2025, 2, 3, 4, 5, 6, 7, 8)),
          '2025-02-03 04:05');
    });

    test('count labels (ITEM-06)', () {
      expect(itemCountLabel(0), '0 items');
      expect(itemCountLabel(1), '1 item');
      expect(itemCountLabel(12), '12 items');
      expect(listCountLabel(1), '1 list');
      expect(listCountLabel(2), '2 lists');
    });
  });
}
