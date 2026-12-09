/// Data model for LoopNotes. See docs/spec/01-data-model.md.
library;

/// A free-text note attached to an item (DATA-02).
class Note {
  String text;
  DateTime timestamp;

  Note({required this.text, required this.timestamp});

  factory Note.fromJson(Map<String, dynamic> json) {
    final text = json['text'];
    final timestamp = json['timestamp'];
    if (text is! String || timestamp is! String) {
      throw const FormatException('Note needs text and timestamp');
    }
    return Note(text: text, timestamp: DateTime.parse(timestamp));
  }

  Map<String, dynamic> toJson() => {
        'text': text,
        'timestamp': timestamp.toIso8601String(),
      };
}

/// An entry in the loop (DATA-01).
class ListItem {
  String id;
  String title;
  List<Note> notes;

  ListItem({required this.id, required this.title, List<Note>? notes})
      : notes = notes ?? [];

  factory ListItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    if (id is! String || title is! String) {
      throw const FormatException('Item needs id and title');
    }
    final notes = json['notes'];
    return ListItem(
      id: id,
      title: title,
      notes: notes is List
          ? notes
              .map((e) => Note.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes.map((note) => note.toJson()).toList(),
      };
}

/// The whole persisted state (DATA-03, DATA-04).
class LoopData {
  /// Current schema version written to the `version` field (DATA-09).
  static const int schemaVersion = 1;

  List<ListItem> items;
  int activeIndex;

  LoopData({required this.items, this.activeIndex = 0}) {
    activeIndex = clampIndex(activeIndex, items.length);
  }

  /// Seed data used on first run (DATA-07).
  factory LoopData.seed() => LoopData(items: [
        ListItem(id: '1', title: 'Item 1'),
        ListItem(id: '2', title: 'Item 2'),
        ListItem(id: '3', title: 'Item 3'),
      ]);

  /// Parses a JSON document. Throws [FormatException] if it is not valid.
  ///
  /// Out-of-range active indexes are reset to 0 (DATA-08) and duplicate
  /// item IDs are replaced with fresh ones (DATA-10).
  factory LoopData.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version != null && (version is! int || version > schemaVersion)) {
      throw FormatException('Unsupported data version: $version');
    }
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items list');
    }
    final items = rawItems
        .map((e) => ListItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _dedupeIds(items);
    final rawIndex = json['activeIndex'];
    return LoopData(items: items, activeIndex: rawIndex is int ? rawIndex : 0);
  }

  Map<String, dynamic> toJson() => {
        'version': schemaVersion,
        'activeIndex': activeIndex,
        'items': items.map((item) => item.toJson()).toList(),
      };

  static int clampIndex(int index, int length) =>
      (index >= 0 && index < length) ? index : 0;

  static void _dedupeIds(List<ListItem> items) {
    final seen = <String>{};
    var counter = 0;
    for (final item in items) {
      while (!seen.add(item.id)) {
        item.id = '${item.id}-${++counter}';
      }
    }
  }
}
