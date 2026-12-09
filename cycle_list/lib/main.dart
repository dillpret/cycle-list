import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'src/backup_file.dart';
import 'src/drive_backup.dart';
import 'src/format.dart';
import 'src/loop_controller.dart';
import 'src/models.dart';
import 'src/storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = LoopController(LoopStorage.platformDefault());
  final drive = DriveBackupController(controller);
  runApp(LoopNotesApp(controller: controller, drive: drive));
  controller.load().then((_) => drive.init());
}

/// The root widget of the application.
class LoopNotesApp extends StatelessWidget {
  const LoopNotesApp({super.key, required this.controller, this.drive});

  final LoopController controller;
  final DriveBackupController? drive;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LoopNotes',
      theme: ThemeData(colorSchemeSeed: Colors.blue),
      home: HomePage(controller: controller, drive: drive),
    );
  }
}

/// The single screen with View and Manage tabs (APP-01).
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller, this.drive});

  final LoopController controller;
  final DriveBackupController? drive;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int _tab = 0; // 0: View, 1: Manage
  bool _warnedUnreadable = false;

  LoopController get c => widget.controller;
  DriveBackupController? get drive => widget.drive;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) drive?.onAppPaused();
  }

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
    bool destructive = true,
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
    await _applyImport(text);
  }

  /// Parses imported text and asks how to apply it (IO-05, IO-07).
  Future<void> _applyImport(String? text) async {
    if (text == null || text.trim().isEmpty) {
      _snack('No valid data found to import.');
      return;
    }

    final AppData data;
    try {
      data = LoopController.parse(text);
    } catch (e) {
      debugPrint('Error importing data: $e');
      _snack('Failed to import data.');
      return;
    }

    final mode = await _chooseImportMode(data, title: 'Import data');
    if (mode == null) return;
    await _applyMode(mode, data);
    if (mounted) _snack('Import successful!');
  }

  /// Asks how to apply imported data: 'add', 'replace', or [keepOption]'s
  /// 'keep' (IO-07, DRIVE-02). Null if cancelled.
  Future<String?> _chooseImportMode(AppData data,
      {required String title, String? keepOption}) {
    final importedItems = data.lists.fold<int>(0, (n, l) => n + l.items.length);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          'Found ${listCountLabel(data.lists.length)} with '
          '${itemCountLabel(importedItems)}. You can add them alongside your '
          'current lists, or replace everything you have now '
          '(${listCountLabel(c.lists.length)}).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          if (keepOption != null)
            TextButton(
              onPressed: () => Navigator.pop(context, 'keep'),
              child: Text(keepOption),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'replace'),
            child: const Text('Replace everything'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'add'),
            child: const Text('Add as new'),
          ),
        ],
      ),
    );
  }

  Future<void> _applyMode(String mode, AppData data) =>
      mode == 'add' ? c.addLists(data) : c.replaceAll(data);

  Future<void> _newList() async {
    final name = await _promptText(
        title: 'New list', hint: 'List name', action: 'Create');
    if (name != null) c.createList(name);
  }

  Future<void> _renameList() async {
    final list = c.currentList;
    if (list == null) return;
    final name = await _promptText(
      title: 'Rename list',
      hint: 'List name',
      action: 'Save',
      initial: list.name,
    );
    if (name != null) c.renameList(list.id, name);
  }

  Future<void> _deleteList() async {
    final list = c.currentList;
    if (list == null) return;
    if (c.lists.length <= 1) {
      _snack("You can't delete your only list.");
      return;
    }
    final ok = await _confirm(
      title: 'Delete list?',
      body: '"${list.name}" and its ${itemCountLabel(list.items.length)} '
          '(with all their notes) will be deleted.',
      action: 'Delete',
    );
    if (ok) c.deleteList(list.id);
  }

  /// Bottom sheet for switching, reordering and creating lists (LIST-02).
  Future<void> _showListPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final lists = c.lists;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text('Lists',
                            style: Theme.of(context).textTheme.titleLarge),
                        const Spacer(),
                        Text(listCountLabel(lists.length)),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ReorderableListView(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      onReorder: c.reorderList,
                      children: [
                        for (int i = 0; i < lists.length; i++)
                          ListTile(
                            key: ValueKey(lists[i].id),
                            leading: Icon(lists[i].id == c.currentList?.id
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked),
                            title: Text(lists[i].name),
                            subtitle:
                                Text(itemCountLabel(lists[i].items.length)),
                            trailing: ReorderableDragStartListener(
                              index: i,
                              child: const Icon(Icons.drag_handle),
                            ),
                            onTap: () {
                              c.selectList(lists[i].id);
                              Navigator.pop(context);
                            },
                          ),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: const Text('New list'),
                    onTap: () {
                      Navigator.pop(context);
                      _newList();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  ///////// Google Drive (DRIVE-*) /////////

  Future<void> _driveCreate() async {
    try {
      if (await drive!.createFile() && mounted) {
        _snack(drive!.error ?? 'Backed up to ${drive!.file!.name}');
      }
    } catch (e) {
      debugPrint('Backup file error: $e');
      if (mounted) _snack("Couldn't create the backup file. Try again.");
    }
  }

  /// Link an existing backup file; offer to restore it first (DRIVE-02).
  Future<void> _driveLinkExisting() async {
    final (LinkedFile, String)? picked;
    try {
      picked = await drive!.pickExisting();
    } catch (e) {
      debugPrint('Backup file error: $e');
      if (mounted) _snack("Couldn't open that file. Try again.");
      return;
    }
    if (picked == null || !mounted) return;
    final (file, text) = picked;
    AppData? data;
    try {
      if (text.trim().isNotEmpty) data = LoopController.parse(text);
    } catch (_) {}
    if (data == null) {
      final ok = await _confirm(
        title: 'Use this file?',
        body: '"${file.name}" has no LoopNotes data. It will be replaced with '
            'a backup of your lists.',
        action: 'Use file',
        destructive: false,
      );
      if (ok) await drive!.adopt(file, backUpNow: true);
      return;
    }
    final mode = await _chooseImportMode(data,
        title: 'Restore from this backup?', keepOption: 'Keep my data');
    if (mode == null) return;
    if (mode == 'keep') {
      await drive!.adopt(file, backUpNow: true);
    } else {
      await _applyMode(mode, data);
      await drive!.adopt(file, backUpNow: true);
    }
    if (mounted) _snack('Backing up to ${file.name}');
  }

  Future<void> _driveRestore() async {
    final String text;
    try {
      text = await drive!.readLinked();
    } catch (e) {
      debugPrint('Backup file error: $e');
      if (mounted) _snack("Couldn't read the backup file.");
      return;
    }
    if (mounted) await _applyImport(text);
  }

  Future<void> _driveBackupNow() async {
    if (await drive!.backupNow()) {
      if (mounted) _snack('Backed up to ${drive!.file!.name}');
    } else if (mounted && drive!.error != null) {
      _snack(drive!.error!);
    }
  }

  String _driveStatus(DriveBackupController d) => switch (d.state) {
        BackupState.running => 'Backing up…',
        BackupState.error => d.error!,
        BackupState.pending => 'Changes waiting to back up',
        _ => d.lastBackupAt == null
            ? 'Not backed up yet'
            : 'Backed up ${formatTimestamp(d.lastBackupAt!)}',
      };

  Widget _buildDriveCard() {
    final d = drive;
    if (d == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        if (!d.available) return const SizedBox.shrink();
        final file = d.file;
        return Card(
          key: const Key('drive-card'),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: file == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Back up to Google Drive'),
                      const SizedBox(height: 4),
                      Text(
                        'Pick a file in Google Drive once. LoopNotes keeps it '
                        'up to date after every change.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Wrap(
                        spacing: 4,
                        children: [
                          TextButton.icon(
                            onPressed: _driveCreate,
                            icon: const Icon(Icons.add_to_drive_outlined),
                            label: const Text('Create backup file'),
                          ),
                          TextButton.icon(
                            onPressed: _driveLinkExisting,
                            icon: const Icon(Icons.folder_open_outlined),
                            label: const Text('Use existing file'),
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(switch (d.state) {
                            BackupState.error => d.unreachable
                                ? Icons.cloud_off_outlined
                                : Icons.error_outline,
                            BackupState.running => Icons.cloud_sync_outlined,
                            BackupState.pending => Icons.cloud_upload_outlined,
                            _ => Icons.cloud_done_outlined,
                          }),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${file.name} in ${file.provider}',
                                    overflow: TextOverflow.ellipsis),
                                Text(_driveStatus(d),
                                    key: const Key('drive-status'),
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Backup options',
                            onSelected: (v) => switch (v) {
                              'choose' => _driveLinkExisting(),
                              'unlink' => d.unlink(),
                              _ => null,
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                  value: 'choose',
                                  child: Text('Choose another file')),
                              PopupMenuItem(
                                  value: 'unlink',
                                  child: Text('Stop backing up')),
                            ],
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 4,
                        children: [
                          if (d.unreachable)
                            TextButton.icon(
                              onPressed: _driveLinkExisting,
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('Choose file again'),
                            )
                          else
                            TextButton.icon(
                              onPressed: d.running ? null : _driveBackupNow,
                              icon: const Icon(Icons.cloud_upload_outlined),
                              label: const Text('Back up now'),
                            ),
                          TextButton.icon(
                            onPressed: d.running ? null : _driveRestore,
                            icon: const Icon(Icons.restore),
                            label: const Text('Restore'),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  ///////// Screens /////////

  Widget _buildViewScreen() {
    final item = c.activeItem;
    if (item == null) {
      return const Center(
        child: Text('No items in this list. Add some in Manage.'),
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
        _buildDriveCard(),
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
          appBar: AppBar(
            title: InkWell(
              key: const Key('list-picker'),
              onTap: c.loaded ? _showListPicker : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      c.loaded ? c.currentListName : 'LoopNotes',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'List options',
                onSelected: (v) => switch (v) {
                  'new' => _newList(),
                  'rename' => _renameList(),
                  'delete' => _deleteList(),
                  _ => null,
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'new', child: Text('New list')),
                  const PopupMenuItem(
                      value: 'rename', child: Text('Rename list')),
                  PopupMenuItem(
                    value: 'delete',
                    enabled: c.lists.length > 1,
                    child: const Text('Delete list'),
                  ),
                ],
              ),
            ],
          ),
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
