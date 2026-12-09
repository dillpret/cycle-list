import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'src/appearance.dart';
import 'src/backup_file.dart';
import 'src/drive_backup.dart';
import 'src/format.dart';
import 'src/loop_controller.dart';
import 'src/models.dart';
import 'src/storage.dart';
import 'src/theme.dart';
import 'src/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = LoopController(LoopStorage.platformDefault());
  final drive = DriveBackupController(controller);
  final appearance = AppearanceController();
  runApp(LoopNotesApp(
      controller: controller, drive: drive, appearance: appearance));
  appearance.load();
  controller.load().then((_) => drive.init());
}

/// The root widget of the application.
class LoopNotesApp extends StatelessWidget {
  const LoopNotesApp({
    super.key,
    required this.controller,
    this.drive,
    this.appearance,
  });

  final LoopController controller;
  final DriveBackupController? drive;
  final AppearanceController? appearance;

  @override
  Widget build(BuildContext context) {
    final a = appearance;
    Widget app(ThemeMode mode) => MaterialApp(
          title: 'LoopNotes',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Flavor.latte),
          darkTheme: buildTheme(Flavor.mocha),
          themeMode: mode,
          home: HomePage(controller: controller, drive: drive, appearance: a),
        );
    if (a == null) return app(ThemeMode.system);
    return ListenableBuilder(
        listenable: a, builder: (context, _) => app(a.mode));
  }
}

/// The single screen with View and Manage tabs (APP-01).
class HomePage extends StatefulWidget {
  const HomePage(
      {super.key, required this.controller, this.drive, this.appearance});

  final LoopController controller;
  final DriveBackupController? drive;
  final AppearanceController? appearance;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int _tab = 0; // 0: View, 1: Manage
  bool _warnedUnreadable = false;

  /// +1 after Next, -1 after Previous; sets the title's slide direction.
  int _direction = 1;

  LoopController get c => widget.controller;
  DriveBackupController? get drive => widget.drive;
  Flavor get f => Flavor.of(context);
  TextTheme get t => Theme.of(context).textTheme;
  Color get listColor => f.accentFor(c.currentList?.id ?? '');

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
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? f.red : f.mauve,
              foregroundColor: f.onAccent,
              minimumSize: const Size(64, 44),
            ),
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
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: field,
            autofocus: true,
            decoration: InputDecoration(hintText: hint),
            textCapitalization: TextCapitalization.sentences,
            keyboardType:
                multiline ? TextInputType.multiline : TextInputType.text,
            minLines: multiline ? 3 : 1,
            maxLines: multiline ? 8 : 1,
            onSubmitted: multiline ? null : (v) => Navigator.pop(context, v),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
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
          final f = Flavor.of(context);
          final t = Theme.of(context).textTheme;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.75),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('Lists', style: t.headlineSmall),
                        const SizedBox(width: 10),
                        Text(listCountLabel(lists.length),
                            style: t.bodyMedium!.copyWith(color: f.subtext0)),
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
                            contentPadding:
                                const EdgeInsets.only(left: 24, right: 12),
                            leading: ListDot(
                                color: f.accentFor(lists[i].id), size: 14),
                            title: Text(lists[i].name,
                                style: t.titleMedium!.copyWith(
                                    fontWeight: lists[i].id == c.currentList?.id
                                        ? FontWeight.w800
                                        : FontWeight.w500)),
                            subtitle: Text(
                                itemCountLabel(lists[i].items.length),
                                style: t.bodySmall),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (lists[i].id == c.currentList?.id)
                                  Icon(Icons.check_rounded, color: f.text),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Icon(Icons.drag_indicator_rounded,
                                        color: f.overlay0),
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              c.selectList(lists[i].id);
                              Navigator.pop(context);
                            },
                          ),
                      ],
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    leading: Icon(Icons.add_rounded, color: f.text),
                    title: Text('New list', style: t.labelLarge),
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

  /// Light, dark or system appearance (DESIGN-04).
  Future<void> _chooseAppearance() async {
    final a = widget.appearance;
    if (a == null) return;
    final choice = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Appearance'),
        children: [
          for (final (mode, label) in [
            (ThemeMode.system, 'Match system'),
            (ThemeMode.light, 'Light (Latte)'),
            (ThemeMode.dark, 'Dark (Mocha)'),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(label),
              trailing: a.mode == mode ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, mode),
            ),
        ],
      ),
    );
    if (choice != null) await a.set(choice);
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
        final (icon, iconColor) = switch (d.state) {
          BackupState.error => (
              d.unreachable ? Icons.cloud_off_outlined : Icons.error_outline,
              f.red
            ),
          BackupState.running => (Icons.cloud_sync_outlined, f.subtext0),
          BackupState.pending => (Icons.cloud_upload_outlined, f.subtext0),
          _ => (Icons.cloud_done_outlined, f.green),
        };
        return Container(
          key: const Key('drive-card'),
          margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          decoration: BoxDecoration(
            color: f.mantle,
            borderRadius: BorderRadius.circular(18),
          ),
          child: file == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cloud_outlined, color: f.subtext0),
                        const SizedBox(width: 12),
                        Text('Back up to Google Drive', style: t.bodyLarge),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(36, 4, 8, 4),
                      child: Text(
                        'Pick a file in Google Drive once. LoopNotes keeps it '
                        'up to date after every change.',
                        style: t.bodySmall,
                      ),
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
                        Icon(icon, color: iconColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${file.name} in ${file.provider}',
                                  style: t.bodyLarge,
                                  overflow: TextOverflow.ellipsis),
                              Text(
                                _driveStatus(d),
                                key: const Key('drive-status'),
                                style: d.state == BackupState.error
                                    ? t.bodySmall!.copyWith(color: f.red)
                                    : t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (d.running)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox.square(
                                dimension: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2)),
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
                          icon: const Icon(Icons.restore_rounded),
                          label: const Text('Restore'),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  ///////// Screens /////////

  Duration get _motion => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 260);

  void _next() {
    _direction = 1;
    c.cycleNext();
  }

  void _previous() {
    _direction = -1;
    c.cyclePrevious();
  }

  Widget _buildEmptyList() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LoopTrack(count: 3, index: -1, color: listColor),
          const SizedBox(height: 28),
          Text('This list is empty', style: t.displaySmall),
          const SizedBox(height: 12),
          Text(
              'Add the things you want to rotate through, then come back '
              'here to step through them one at a time.',
              style: t.bodyLarge!.copyWith(color: f.subtext1)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => setState(() => _tab = 1),
            style: FilledButton.styleFrom(
                backgroundColor: listColor, foregroundColor: f.onAccent),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add items'),
          ),
        ],
      ),
    );
  }

  Widget _buildViewScreen() {
    final item = c.activeItem;
    if (item == null) return _buildEmptyList();
    final items = c.items;
    final index = c.activeIndex;
    final nextTitle =
        items.length > 1 ? items[(index + 1) % items.length].title : null;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          sliver: SliverList.list(children: [
            LoopTrack(count: items.length, index: index, color: listColor),
            const SizedBox(height: 10),
            Text('${index + 1} of ${items.length}',
                key: const Key('position'), style: t.bodySmall),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: _motion,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topLeft,
                children: [...previous, if (current != null) current],
              ),
              transitionBuilder: (child, anim) {
                final incoming = child.key == ValueKey(item.id);
                final dx = 0.12 * _direction * (incoming ? 1 : -1);
                return FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: Offset(dx, 0), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                );
              },
              child: SizedBox(
                key: ValueKey(item.id),
                width: double.infinity,
                child: Text(item.title, style: t.displaySmall),
              ),
            ),
            const SizedBox(height: 8),
            if (nextTitle != null)
              Text('Next up: $nextTitle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium!.copyWith(color: f.subtext0)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('previous'),
                    onPressed: _previous,
                    style: FilledButton.styleFrom(
                      backgroundColor: f.surface0,
                      foregroundColor: f.text,
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Previous'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('next'),
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: listColor,
                      foregroundColor: f.onAccent,
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Next'),
                    iconAlignment: IconAlignment.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('Notes', style: t.titleLarge),
                const SizedBox(width: 8),
                if (item.notes.isNotEmpty)
                  Text('${item.notes.length}',
                      style: t.titleLarge!.copyWith(color: f.overlay0)),
                const Spacer(),
                TextButton.icon(
                  key: const Key('add-note'),
                  onPressed: _addNote,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add note'),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ]),
        ),
        if (item.notes.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Notes you add stay with this item, newest first.',
                style: t.bodyMedium!.copyWith(color: f.subtext0),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 4, 12, 32),
            sliver: SliverList.builder(
              itemCount: item.notes.length,
              itemBuilder: (context, i) => _buildNote(item.notes[i], i),
            ),
          ),
      ],
    );
  }

  Widget _buildNote(Note note, int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 3,
              decoration: BoxDecoration(
                color: index == 0 ? listColor : f.surface0,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 4),
                    child: Text(formatTimestamp(note.timestamp),
                        style: t.bodySmall),
                  ),
                  SelectableText(note.text, style: t.bodyLarge),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  tooltip: 'Copy note',
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  icon: const Icon(Icons.content_copy_rounded),
                  onPressed: () => _copyNote(note),
                ),
                IconButton(
                  tooltip: 'Delete note',
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _deleteNote(index),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageScreen() {
    final items = c.items;
    final active = c.activeItem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  itemCountLabel(items.length),
                  key: const Key('item-count'),
                  style: t.headlineSmall,
                ),
              ),
              TextButton.icon(
                onPressed: _exportData,
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('Export'),
              ),
              TextButton.icon(
                onPressed: _importData,
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Import'),
              ),
            ],
          ),
        ),
        _buildDriveCard(),
        Expanded(
          child: items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Text(
                    'No items yet. Tap Add item to start this list.',
                    style: t.bodyLarge!.copyWith(color: f.subtext0),
                  ),
                )
              : ReorderableListView(
                  onReorder: c.reorderItem,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (int index = 0; index < items.length; index++)
                      _buildItemRow(items[index], index,
                          isActive: identical(items[index], active)),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildItemRow(ListItem item, int index, {required bool isActive}) {
    final notes = item.notes.length;
    return Material(
      key: ValueKey(item.id),
      color: f.base,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: f.surface0)),
        ),
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(Icons.drag_indicator_rounded, color: f.overlay0),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: t.bodyLarge!.copyWith(
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w400)),
                  if (isActive || notes > 0)
                    Row(
                      children: [
                        if (isActive) ...[
                          ListDot(color: listColor, size: 8),
                          const SizedBox(width: 6),
                          Text('Current', style: t.bodySmall),
                          if (notes > 0) const SizedBox(width: 12),
                        ],
                        if (notes > 0)
                          Text(notes == 1 ? '1 note' : '$notes notes',
                              style: t.bodySmall),
                      ],
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit item',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _renameItem(index),
            ),
            IconButton(
              tooltip: 'Delete item',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _removeItem(index),
            ),
          ],
        ),
      ),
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
            titleSpacing: 12,
            title: InkWell(
              key: const Key('list-picker'),
              borderRadius: BorderRadius.circular(12),
              onTap: c.loaded ? _showListPicker : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (c.loaded) ...[
                      ListDot(color: listColor),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        c.loaded ? c.currentListName : 'LoopNotes',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.expand_more_rounded, color: f.subtext0),
                  ],
                ),
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'List options',
                onSelected: (v) => switch (v) {
                  'new' => _newList(),
                  'rename' => _renameList(),
                  'delete' => _deleteList(),
                  'appearance' => _chooseAppearance(),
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
                  if (widget.appearance != null) ...[
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                        value: 'appearance', child: Text('Appearance')),
                  ],
                ],
              ),
            ],
          ),
          body: SafeArea(
            bottom: false,
            child: _tab == 0 ? _buildViewScreen() : _buildManageScreen(),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.autorenew_rounded), label: 'View'),
              NavigationDestination(
                  icon: Icon(Icons.format_list_bulleted_rounded),
                  label: 'Manage'),
            ],
          ),
          floatingActionButton: _tab == 1
              ? FloatingActionButton.extended(
                  tooltip: 'Add item',
                  backgroundColor: listColor,
                  foregroundColor: f.onAccent,
                  elevation: 0,
                  onPressed: _addItem,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add item'),
                )
              : null,
        );
      },
    );
  }
}
