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

/// One loop: a named, ordered list of items with its own active item
/// (LIST-01).
class LoopList {
  String id;
  String name;
  List<ListItem> items;
  int activeIndex;

  LoopList({
    required this.id,
    required this.name,
    List<ListItem>? items,
    int activeIndex = 0,
  })  : items = items ?? [],
        activeIndex = 0 {
    this.activeIndex = clampIndex(activeIndex, this.items.length);
  }

  ListItem? get activeItem => items.isEmpty ? null : items[activeIndex];

  /// Parses the per-list fields shared by v1 documents and v2 lists.
  factory LoopList.fromJson(Map<String, dynamic> json,
      {required String id, required String name}) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items list');
    }
    final items = rawItems
        .map((e) => ListItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    dedupeIds(items, (e) => e.id, (e, id) => e.id = id);
    final rawIndex = json['activeIndex'];
    return LoopList(
      id: id,
      name: name,
      items: items,
      activeIndex: rawIndex is int ? rawIndex : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'activeIndex': activeIndex,
        'items': items.map((item) => item.toJson()).toList(),
      };

  static int clampIndex(int index, int length) =>
      (index >= 0 && index < length) ? index : 0;
}

/// The whole persisted state (DATA-03, DATA-04): every list, and which one
/// is selected.
class AppData {
  /// Current schema version written to the `version` field (DATA-09).
  static const int schemaVersion = 2;

  /// Name given to the list made from a version 1 document (DATA-11).
  static const String defaultListName = 'My list';

  List<LoopList> lists;
  String activeListId;

  AppData({required this.lists, String? activeListId})
      : activeListId = activeListId ?? '' {
    if (!lists.any((l) => l.id == this.activeListId)) {
      this.activeListId = lists.isEmpty ? '' : lists.first.id;
    }
  }

  LoopList? get activeList {
    for (final l in lists) {
      if (l.id == activeListId) return l;
    }
    return null;
  }

  /// Seed data used on first run (DATA-07).
  factory AppData.seed() => AppData(lists: [
        LoopList(id: 'list-1', name: defaultListName, items: [
          ListItem(id: '1', title: 'Item 1'),
          ListItem(id: '2', title: 'Item 2'),
          ListItem(id: '3', title: 'Item 3'),
        ]),
      ]);

  /// Parses a JSON document of any supported version. Throws
  /// [FormatException] if it is not valid.
  factory AppData.fromJson(Map<String, dynamic> json) {
    final version = json['version'] ?? 1;
    if (version is! int || version < 1 || version > schemaVersion) {
      throw FormatException('Unsupported data version: $version');
    }
    if (version == 1) {
      // DATA-11: a version 1 document is one list.
      return AppData(lists: [
        LoopList.fromJson(json, id: 'list-1', name: defaultListName),
      ]);
    }
    final rawLists = json['lists'];
    if (rawLists is! List || rawLists.isEmpty) {
      throw const FormatException('Missing lists');
    }
    final lists = <LoopList>[];
    for (final raw in rawLists) {
      final m = Map<String, dynamic>.from(raw as Map);
      final id = m['id'];
      final name = m['name'];
      if (id is! String || name is! String) {
        throw const FormatException('List needs id and name');
      }
      lists.add(LoopList.fromJson(m, id: id, name: name));
    }
    dedupeIds(lists, (l) => l.id, (l, id) => l.id = id);
    final active = json['activeListId'];
    return AppData(
        lists: lists, activeListId: active is String ? active : null);
  }

  Map<String, dynamic> toJson() => {
        'version': schemaVersion,
        'activeListId': activeListId,
        'lists': lists.map((l) => l.toJson()).toList(),
      };
}

/// Gives repeated IDs a `-N` suffix so every ID is unique (DATA-10).
void dedupeIds<T>(
    List<T> things, String Function(T) getId, void Function(T, String) setId) {
  final seen = <String>{};
  var counter = 0;
  for (final t in things) {
    while (!seen.add(getId(t))) {
      setId(t, '${getId(t)}-${++counter}');
    }
  }
}
