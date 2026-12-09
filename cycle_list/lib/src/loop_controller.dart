import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'storage.dart';

/// Holds the app state and applies every change described in the spec.
/// The UI only reads from this and calls its methods.
class LoopController extends ChangeNotifier {
  LoopController(this._storage);

  final LoopStorage _storage;
  AppData _data = AppData(lists: []);
  bool _loaded = false;

  /// Set when saved data could not be read on startup (DATA-07). Holds where
  /// the unreadable copy was kept.
  String? recoveredUnreadableAs;

  bool get loaded => _loaded;

  ///////// Lists (LIST-*) /////////

  List<LoopList> get lists => List.unmodifiable(_data.lists);
  LoopList? get currentList => _data.activeList;
  String get currentListName => currentList?.name ?? '';

  void selectList(String id) {
    if (_data.activeListId == id || !_data.lists.any((l) => l.id == id)) {
      return;
    }
    _data.activeListId = id;
    _changed();
  }

  /// Creates an empty list after the others and selects it (LIST-03).
  void createList(String name) {
    name = name.trim();
    if (name.isEmpty) return;
    final list = LoopList(id: _newId(), name: name);
    _data.lists.add(list);
    _data.activeListId = list.id;
    _changed();
  }

  void renameList(String id, String name) {
    name = name.trim();
    if (name.isEmpty) return;
    _listById(id)?.name = name;
    _changed();
  }

  /// Deletes a list and everything in it. The last list cannot be deleted
  /// (LIST-05).
  void deleteList(String id) {
    if (_data.lists.length <= 1) return;
    final index = _data.lists.indexWhere((l) => l.id == id);
    if (index < 0) return;
    _data.lists.removeAt(index);
    if (_data.activeListId == id) {
      _data.activeListId =
          _data.lists[index < _data.lists.length ? index : index - 1].id;
    }
    _changed();
  }

  /// Moves a list. [newIndex] uses ReorderableListView semantics (LIST-06).
  void reorderList(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    _data.lists.insert(newIndex, _data.lists.removeAt(oldIndex));
    _changed();
  }

  LoopList? _listById(String id) {
    for (final l in _data.lists) {
      if (l.id == id) return l;
    }
    return null;
  }

  ///////// Items in the current list /////////

  List<ListItem> get items => List.unmodifiable(currentList?.items ?? []);
  int get activeIndex => currentList?.activeIndex ?? 0;
  ListItem? get activeItem => currentList?.activeItem;

  /// Loads saved data (APP-03, DATA-07, DATA-08).
  Future<void> load() async {
    String? raw;
    try {
      raw = await _storage.read();
    } catch (e) {
      debugPrint('Error reading data: $e');
    }
    if (raw == null || raw.trim().isEmpty) {
      _data = AppData.seed();
    } else {
      try {
        _data = parse(raw);
      } catch (e) {
        debugPrint('Saved data unreadable: $e');
        recoveredUnreadableAs = await _storage.preserveUnreadable(raw);
        _data = AppData.seed();
      }
    }
    _loaded = true;
    notifyListeners();
  }

  String exportJson() => jsonEncode(_data.toJson());

  /// Parses [json] without applying it. Throws [FormatException] if invalid.
  static AppData parse(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! Map) throw const FormatException('Not a JSON object');
    return AppData.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// Replaces all data with [data] (IO-05).
  Future<void> replaceAll(AppData data) {
    _data = data;
    return _changed();
  }

  /// Adds every list in [data] after the existing lists, without changing
  /// them, and selects the first added list (IO-07).
  Future<void> addLists(AppData data) {
    if (data.lists.isEmpty) return Future.value();
    final taken = _data.lists.map((l) => l.id).toSet();
    for (final list in data.lists) {
      if (taken.contains(list.id)) list.id = _newId();
      taken.add(list.id);
      _data.lists.add(list);
    }
    _data.activeListId = data.lists.first.id;
    return _changed();
  }

  void cycleNext() {
    final list = currentList;
    if (list == null || list.items.isEmpty) return;
    list.activeIndex = (list.activeIndex + 1) % list.items.length;
    _changed();
  }

  void cyclePrevious() {
    final list = currentList;
    if (list == null || list.items.isEmpty) return;
    final n = list.items.length;
    list.activeIndex = (list.activeIndex - 1 + n) % n;
    _changed();
  }

  void addItem(String title) {
    title = title.trim();
    final list = currentList;
    if (title.isEmpty || list == null) return;
    list.items.add(ListItem(id: _newId(), title: title));
    if (list.items.length == 1) list.activeIndex = 0;
    _changed();
  }

  void renameItem(int index, String title) {
    title = title.trim();
    if (title.isEmpty) return;
    currentList!.items[index].title = title;
    _changed();
  }

  /// Removes an item, keeping the same item active where possible (ITEM-04).
  void removeItem(int index) {
    final list = currentList!;
    list.items.removeAt(index);
    if (index < list.activeIndex) {
      list.activeIndex--;
    } else if (list.activeIndex >= list.items.length) {
      list.activeIndex = 0;
    }
    _changed();
  }

  /// Moves an item. [newIndex] uses ReorderableListView semantics (the
  /// position before removal). The active item stays active (ITEM-05).
  void reorderItem(int oldIndex, int newIndex) {
    final list = currentList!;
    if (newIndex > oldIndex) newIndex--;
    final active = list.activeItem;
    list.items.insert(newIndex, list.items.removeAt(oldIndex));
    if (active != null) list.activeIndex = list.items.indexOf(active);
    _changed();
  }

  void addNote(String text) {
    text = text.trim();
    final item = activeItem;
    if (text.isEmpty || item == null) return;
    item.notes.insert(0, Note(text: text, timestamp: DateTime.now()));
    _changed();
  }

  void deleteNote(int noteIndex) {
    activeItem?.notes.removeAt(noteIndex);
    _changed();
  }

  int _lastId = 0;

  /// A new ID, unique across lists and items in this session.
  String _newId() {
    var id = DateTime.now().millisecondsSinceEpoch;
    if (id <= _lastId) id = _lastId + 1;
    final existing = {
      for (final l in _data.lists) ...[l.id, ...l.items.map((e) => e.id)]
    };
    while (existing.contains('$id')) {
      id++;
    }
    _lastId = id;
    return '$id';
  }

  Future<void> _pendingWrite = Future.value();

  /// Increases on every change; used to tell whether a backup is stale.
  int get revision => _revision;
  int _revision = 0;

  /// Notifies the UI and saves (DATA-06). Writes run one at a time, in order.
  Future<void> _changed() {
    _revision++;
    notifyListeners();
    final json = exportJson();
    return _pendingWrite = _pendingWrite
        .then((_) => _storage.write(json))
        .catchError((Object e) => debugPrint('Error saving data: $e'));
  }
}
