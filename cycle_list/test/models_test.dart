import 'dart:convert';

import 'package:cycle_list/src/format.dart';
import 'package:cycle_list/src/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LoopData.fromJson (DATA-04)', () {
    test('reads v0 documents without a version field', () {
      final data = LoopData.fromJson({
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
      expect(data.items.map((e) => e.title), ['A', 'B']);
      expect(data.activeIndex, 1);
      expect(data.items[1].notes.single.text, 'hi');
      expect(data.items[0].notes, isEmpty);
    });

    test('writes the schema version (DATA-09)', () {
      final json = LoopData(items: []).toJson();
      expect(json['version'], LoopData.schemaVersion);
    });

    test('rejects newer versions', () {
      expect(() => LoopData.fromJson({'version': 99, 'items': []}),
          throwsFormatException);
    });

    test('rejects missing required fields', () {
      expect(() => LoopData.fromJson({}), throwsFormatException);
      expect(
          () => LoopData.fromJson({
                'items': [
                  {'id': 'a'}
                ]
              }),
          throwsFormatException);
    });

    test('resets out-of-range activeIndex (DATA-08, KI-07)', () {
      for (final bad in [-1, 2, 99]) {
        final data = LoopData.fromJson({
          'activeIndex': bad,
          'items': [
            {'id': 'a', 'title': 'A'},
            {'id': 'b', 'title': 'B'},
          ],
        });
        expect(data.activeIndex, 0, reason: 'activeIndex $bad');
      }
    });

    test('makes duplicate ids unique (DATA-10, KI-11)', () {
      final data = LoopData.fromJson({
        'items': [
          {'id': 'x', 'title': 'A'},
          {'id': 'x', 'title': 'B'},
          {'id': 'x', 'title': 'C'},
        ],
      });
      expect(data.items.map((e) => e.id).toSet(), hasLength(3));
      expect(data.items.first.id, 'x');
    });

    test('round trips', () {
      final original = LoopData(activeIndex: 1, items: [
        ListItem(id: '1', title: 'A'),
        ListItem(id: '2', title: 'B', notes: [
          Note(text: 'line 1\nline 2', timestamp: DateTime(2025, 1, 2, 3, 4)),
        ]),
      ]);
      final copy = LoopData.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(copy.toJson()), jsonEncode(original.toJson()));
    });
  });

  group('formatting', () {
    test('timestamps have no seconds (VIEW-05, KI-08)', () {
      expect(formatTimestamp(DateTime(2025, 2, 3, 4, 5, 6, 7, 8)),
          '2025-02-03 04:05');
    });

    test('item count label (ITEM-06)', () {
      expect(itemCountLabel(0), '0 items');
      expect(itemCountLabel(1), '1 item');
      expect(itemCountLabel(12), '12 items');
    });
  });
}
