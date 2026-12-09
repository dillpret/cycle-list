import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'storage.dart';

/// Holds the app state and applies every change described in the spec.
/// The UI only reads from this and calls its methods.
class LoopController extends ChangeNotifier {
  LoopController(this._storage);

  final LoopStorage _storage;
  LoopData _data = LoopData(items: []);
  bool _loaded = false;

  /// Set when saved data could not be read on startup (DATA-07). Holds where
  /// the unreadable copy was kept.
  String? recoveredUnreadableAs;

  bool get loaded => _loaded;
  List<ListItem> get items => List.unmodifiable(_data.items);
  int get activeIndex => _data.activeIndex;
  ListItem? get activeItem =>
      _data.items.isEmpty ? null : _data.items[_data.activeIndex];

  /// Loads saved data (APP-03, DATA-07, DATA-08).
  Future<void> load() async {
    String? raw;
    try {
      raw = await _storage.read();
    } catch (e) {
      debugPrint('Error reading data: $e');
    }
    if (raw == null || raw.trim().isEmpty) {
      _data = LoopData.seed();
    } else {
      try {
        _data = LoopData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Saved data unreadable: $e');
        recoveredUnreadableAs = await _storage.preserveUnreadable(raw);
        _data = LoopData.seed();
      }
    }
    _loaded = true;
    notifyListeners();
  }

  String exportJson() => jsonEncode(_data.toJson());

  /// Parses [json] without applying it. Throws [FormatException] if invalid.
  static LoopData parse(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! Map) throw const FormatException('Not a JSON object');
    return LoopData.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// Replaces all data with [data] (IO-05).
  Future<void> replaceAll(LoopData data) async {
    _data = data;
    await _changed();
  }

  void cycleNext() {
    if (_data.items.isEmpty) return;
    _data.activeIndex = (_data.activeIndex + 1) % _data.items.length;
    _changed();
  }

  void cyclePrevious() {
    if (_data.items.isEmpty) return;
    final n = _data.items.length;
    _data.activeIndex = (_data.activeIndex - 1 + n) % n;
    _changed();
  }

  void addItem(String title) {
    title = title.trim();
    if (title.isEmpty) return;
    _data.items.add(ListItem(id: _newId(), title: title));
    if (_data.items.length == 1) _data.activeIndex = 0;
    _changed();
  }

  void renameItem(int index, String title) {
    title = title.trim();
    if (title.isEmpty) return;
    _data.items[index].title = title;
    _changed();
  }

  /// Removes an item, keeping the same item active where possible (ITEM-04).
  void removeItem(int index) {
    _data.items.removeAt(index);
    if (index < _data.activeIndex) {
      _data.activeIndex--;
    } else if (_data.activeIndex >= _data.items.length) {
      _data.activeIndex = 0;
    }
    _changed();
  }

  /// Moves an item. [newIndex] uses ReorderableListView semantics (the
  /// position before removal). The active item stays active (ITEM-05).
  void reorderItem(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final active = activeItem;
    final moved = _data.items.removeAt(oldIndex);
    _data.items.insert(newIndex, moved);
    if (active != null) _data.activeIndex = _data.items.indexOf(active);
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
  String _newId() {
    var id = DateTime.now().millisecondsSinceEpoch;
    if (id <= _lastId) id = _lastId + 1;
    _lastId = id;
    final existing = _data.items.map((e) => e.id).toSet();
    while (existing.contains('$id')) {
      id++;
    }
    return '$id';
  }

  Future<void> _pendingWrite = Future.value();

  /// Notifies the UI and saves (DATA-06). Writes run one at a time, in order.
  Future<void> _changed() {
    notifyListeners();
    final json = exportJson();
    return _pendingWrite = _pendingWrite
        .then((_) => _storage.write(json))
        .catchError((Object e) => debugPrint('Error saving data: $e'));
  }
}
