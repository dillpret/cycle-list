import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'src/format.dart';
import 'src/loop_controller.dart';
import 'src/models.dart';
import 'src/storage.dart';

void main() {
  final controller = LoopController(LoopStorage.platformDefault());
  runApp(LoopNotesApp(controller: controller));
  controller.load();
}

/// The root widget of the application.
class LoopNotesApp extends StatelessWidget {
  const LoopNotesApp({super.key, required this.controller});

  final LoopController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LoopNotes',
      theme: ThemeData(colorSchemeSeed: Colors.blue),
      home: HomePage(controller: controller),
    );
  }
}

/// The single screen with View and Manage tabs (APP-01).
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final LoopController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0; // 0: View, 1: Manage
  bool _warnedUnreadable = false;

  LoopController get c => widget.controller;

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Shows a confirmation dialog. Resolves true only if confirmed.
  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Single text-field dialog used for add item, rename item and add note.
  Future<String?> _promptText({
    required String title,
    required String hint,
    required String action,
    String initial = '',
    bool multiline = false,
  }) {
    final field = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: field,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          keyboardType:
              multiline ? TextInputType.multiline : TextInputType.text,
          maxLines: multiline ? null : 1,
          onSubmitted: multiline ? null : (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, field.text),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  ///////// Actions /////////

  Future<void> _addItem() async {
    final title = await _promptText(
        title: 'Add Item', hint: 'Enter item title', action: 'Add');
    if (title != null) c.addItem(title);
  }

  Future<void> _renameItem(int index) async {
    final title = await _promptText(
      title: 'Edit Item',
      hint: 'Enter new title',
      action: 'Save',
      initial: c.items[index].title,
    );
    if (title != null) c.renameItem(index, title);
  }

  Future<void> _removeItem(int index) async {
    final item = c.items[index];
    final n = item.notes.length;
    final ok = await _confirm(
      title: 'Delete item?',
      body: n == 0
          ? '"${item.title}" will be deleted.'
          : '"${item.title}" and its $n ${n == 1 ? 'note' : 'notes'} will be deleted.',
      action: 'Delete',
    );
    if (ok) c.removeItem(index);
  }

  Future<void> _addNote() async {
    final text = await _promptText(
      title: 'Add Note',
      hint: 'Enter note text',
      action: 'Add',
      multiline: true,
    );
    if (text != null) c.addNote(text);
  }

  Future<void> _deleteNote(int index) async {
    final ok = await _confirm(
      title: 'Delete note?',
      body: 'This note will be deleted.',
      action: 'Delete',
    );
    if (ok) c.deleteNote(index);
  }

  Future<void> _copyNote(Note note) async {
    await Clipboard.setData(ClipboardData(text: note.text));
    if (mounted) _snack('Note copied');
  }

  Future<void> _exportData() async {
    try {
      await Share.share(c.exportJson(), subject: 'Exported LoopNotes Data');
    } catch (e) {
      debugPrint('Error exporting data: $e');
      _snack('Failed to export data.');
    }
  }

  Future<void> _importData() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import Data'),
        content: const Text('Choose how you want to import your data.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'file'),
            child: const Text('From File'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'clipboard'),
            child: const Text('From Clipboard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (choice == null) return;

    String? text;
    try {
      if (choice == 'file') {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
          withData: true, // bytes work on every platform, including web
        );
        final bytes = result?.files.single.bytes;
        if (bytes != null) text = utf8.decode(bytes);
      } else {
        text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      }
    } catch (e) {
      debugPrint('Error reading import source: $e');
    }
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      _snack('No valid data found to import.');
      return;
    }

    final LoopData data;
    try {
      data = LoopController.parse(text);
    } catch (e) {
      debugPrint('Error importing data: $e');
      _snack('Failed to import data.');
      return;
    }

    final ok = await _confirm(
      title: 'Replace all data?',
      body: 'Your current ${itemCountLabel(c.items.length)} and their notes '
          'will be replaced with ${itemCountLabel(data.items.length)} from '
          'the import.',
      action: 'Replace',
    );
    if (!ok) return;
    await c.replaceAll(data);
    if (mounted) _snack('Import successful!');
  }

  ///////// Screens /////////

  Widget _buildViewScreen() {
    final item = c.activeItem;
    if (item == null) {
      return const Center(
        child: Text('No items available. Please add items in manage mode.'),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                item.title,
                style: const TextStyle(fontSize: 24),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('previous'),
                      onPressed: c.cyclePrevious,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('next'),
                      onPressed: c.cycleNext,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                      iconAlignment: IconAlignment.end,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Notes', style: TextStyle(fontSize: 20)),
              IconButton(
                key: const Key('add-note'),
                tooltip: 'Add note',
                icon: const Icon(Icons.add),
                onPressed: _addNote,
              ),
            ],
          ),
        ),
        Expanded(
          child: item.notes.isEmpty
              ? const Center(child: Text('No notes yet.'))
              : ListView.builder(
                  itemCount: item.notes.length,
                  itemBuilder: (context, index) {
                    final note = item.notes[index];
                    return ListTile(
                      title: SelectableText(note.text),
                      subtitle: Text(formatTimestamp(note.timestamp)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Copy note',
                            icon: const Icon(Icons.copy),
                            onPressed: () => _copyNote(note),
                          ),
                          IconButton(
                            tooltip: 'Delete note',
                            icon: const Icon(Icons.delete),
                            onPressed: () => _deleteNote(index),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildManageScreen() {
    final items = c.items;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: _exportData,
                icon: const Icon(Icons.share),
                label: const Text('Export'),
              ),
              ElevatedButton.icon(
                onPressed: _importData,
                icon: const Icon(Icons.upload_file),
                label: const Text('Import'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              itemCountLabel(items.length),
              key: const Key('item-count'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Text('No items. Add some using the button below.'))
              : ReorderableListView(
                  onReorder: c.reorderItem,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (int index = 0; index < items.length; index++)
                      Card(
                        key: ValueKey(items[index].id),
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        child: ListTile(
                          title: Text(items[index].title),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit item',
                                icon: const Icon(Icons.edit),
                                onPressed: () => _renameItem(index),
                              ),
                              IconButton(
                                tooltip: 'Delete item',
                                icon: const Icon(Icons.delete),
                                onPressed: () => _removeItem(index),
                              ),
                              const Icon(Icons.drag_handle),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (c.recoveredUnreadableAs != null && !_warnedUnreadable) {
          _warnedUnreadable = true;
          WidgetsBinding.instance.addPostFrameCallback(
              (_) => _snack('Saved data could not be read. A copy was kept as '
                  '${c.recoveredUnreadableAs}.'));
        }
        return Scaffold(
          appBar: AppBar(title: const Text('LoopNotes')),
          body: _tab == 0 ? _buildViewScreen() : _buildManageScreen(),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _tab,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.visibility), label: 'View'),
              BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Manage'),
            ],
            onTap: (index) => setState(() => _tab = index),
          ),
          floatingActionButton: _tab == 1
              ? FloatingActionButton(
                  tooltip: 'Add item',
                  onPressed: _addItem,
                  child: const Icon(Icons.add),
                )
              : null,
        );
      },
    );
  }
}
