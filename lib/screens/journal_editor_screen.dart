import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/journal_entry.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';
import '../services/journal_repository.dart';
import '../services/remote_config_service.dart';

/// Journal editor with debounced autosave and conflict recovery.
///
/// Autosave: 2 seconds after the user stops typing, and when leaving.
/// Conflict: every save says which version it was based on. If another
/// device saved first, the user chooses "Keep mine" (overwrite on top of the
/// newer version) or "Use theirs" (discard local edits). Nothing is lost
/// silently.
class JournalEditorScreen extends StatefulWidget {
  const JournalEditorScreen({super.key, required this.entryId, this.prompt});
  final String entryId; // 'new' for a new entry
  final String? prompt; // from the reflection prompt card
  @override
  State<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

enum _SaveState { idle, dirty, saving, saved, error, conflict }

class _JournalEditorScreenState extends State<JournalEditorScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  Timer? _debounce;
  String? _id;
  int _version = 0;
  String? _imagePath;
  String? _imageUrl;
  double? _uploadProgress;
  bool _loading = true;
  _SaveState _state = _SaveState.idle;
  String? _message;
  bool _dialogOpen = false;

  late final AppServices _s = context.read<AppServices>();
  late final String _uid = context.read<AuthService>().user!.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.entryId != 'new') {
      try {
        final e = await _s.journal.get(_uid, widget.entryId);
        if (e != null) _apply(e);
      } catch (e) {
        _message = 'Could not load this entry.';
      }
    } else if (widget.prompt != null) {
      _body.text = '${widget.prompt}\n\n';
    }
    _title.addListener(_onEdit);
    _body.addListener(_onEdit);
    if (mounted) setState(() => _loading = false);
  }

  void _apply(JournalEntry e) {
    _id = e.id;
    _version = e.version;
    _title.text = e.title;
    _body.text = e.body;
    _imagePath = e.imagePath;
    if (e.imagePath != null && _s.journal.photosAvailable) {
      _s.journal.photoUrl(e.imagePath!).then((u) => mounted ? setState(() => _imageUrl = u) : null).catchError((_) => null);
    }
  }

  void _onEdit() {
    if (_state == _SaveState.conflict) return;
    setState(() => _state = _SaveState.dirty);
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), _save);
  }

  Future<void> _save({bool force = false}) async {
    _debounce?.cancel();
    if (_state == _SaveState.saving || (_state == _SaveState.conflict && !force)) return;
    final err = JournalEntry.validate(_title.text, _body.text);
    if (err != null) {
      if (_id == null) return; // nothing to save yet
      setState(() {
        _state = _SaveState.error;
        _message = err;
      });
      return;
    }
    setState(() => _state = _SaveState.saving);
    try {
      if (_id == null) {
        _id = await _s.journal.create(_uid, title: _title.text, body: _body.text);
        _version = 1;
        _s.analytics.journalSaved(isNew: true, fromPrompt: widget.prompt != null);
      } else {
        _version = await _s.journal.save(_uid, _id!,
            baseVersion: _version, title: _title.text, body: _body.text, imagePath: _imagePath);
        _s.analytics.journalSaved(isNew: false, fromPrompt: widget.prompt != null);
      }
      if (mounted) setState(() => _state = _SaveState.saved);
    } on JournalConflict catch (c) {
      if (mounted) await _resolveConflict(c.server);
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() {
          _state = _SaveState.error;
          _message = e.code == 'unavailable' ? 'Offline. Your text is still here; it will retry when you edit again.' : 'Save failed (${e.code}).';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _state = _SaveState.error;
          _message = '$e';
        });
      }
    }
  }

  Future<void> _resolveConflict(JournalEntry server) async {
    if (_dialogOpen) return;
    setState(() => _state = _SaveState.conflict);
    _dialogOpen = true;
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        key: const Key('conflict-dialog'),
        title: const Text('This entry changed on another device'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Newer saved version:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(server.body, maxLines: 6, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            const Text('Your unsaved version:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(_body.text, maxLines: 6, overflow: TextOverflow.ellipsis),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'theirs'), child: const Text('Use theirs')),
          FilledButton(onPressed: () => Navigator.pop(c, 'mine'), child: const Text('Keep mine')),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    _s.analytics.journalConflict(choice ?? 'mine');
    if (choice == 'theirs') {
      _title.removeListener(_onEdit);
      _body.removeListener(_onEdit);
      _apply(server);
      _title.addListener(_onEdit);
      _body.addListener(_onEdit);
      setState(() => _state = _SaveState.saved);
    } else {
      _version = server.version; // rebase local text on the newer version
      setState(() => _state = _SaveState.dirty);
      await _save(force: true);
    }
  }

  Future<void> _addPhoto() async {
    if (_id == null) await _save();
    if (_id == null) {
      setState(() => _message = 'Write something first, then add a photo.');
      return;
    }
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
    if (picked == null) return;
    setState(() => _uploadProgress = 0);
    _s.journal.uploadPhoto(_uid, _id!, File(picked.path), (path) async {
      _imagePath = path;
      await _save();
      final url = await _s.journal.photoUrl(path);
      if (mounted) setState(() => _imageUrl = url);
    }).listen(
      (p) => mounted ? setState(() => _uploadProgress = p) : null,
      onDone: () => mounted ? setState(() => _uploadProgress = null) : null,
      onError: (_) {
        if (mounted) {
          setState(() {
            _uploadProgress = null;
            _message = 'Photo upload failed. Check your connection and try again.';
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Save on leave, without touching widget state (the screen is closing).
    if (_state == _SaveState.dirty && JournalEntry.validate(_title.text, _body.text) == null) {
      final title = _title.text, body = _body.text;
      if (_id == null) {
        _s.journal.create(_uid, title: title, body: body).ignore();
      } else {
        _s.journal.save(_uid, _id!, baseVersion: _version, title: title, body: body, imagePath: _imagePath).ignore();
      }
    }
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  String get _status => switch (_state) {
        _SaveState.idle => '',
        _SaveState.dirty => 'Unsaved changes',
        _SaveState.saving => 'Saving…',
        _SaveState.saved => 'Saved (v$_version)',
        _SaveState.error => _message ?? 'Error',
        _SaveState.conflict => 'Conflict: choose a version',
      };

  @override
  Widget build(BuildContext context) {
    final photosOn = context.watch<RemoteConfigService>().journalPhotosEnabled && _s.journal.photosAvailable;
    return Scaffold(
      appBar: AppBar(
        title: Text(_id == null ? 'New entry' : 'Edit entry'),
        actions: [
          if (photosOn) IconButton(tooltip: 'Add photo', onPressed: _uploadProgress == null ? _addPhoto : null, icon: const Icon(Icons.add_photo_alternate_outlined)),
          IconButton(key: const Key('save-journal'), tooltip: 'Save now', onPressed: _save, icon: const Icon(Icons.check)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(_status, key: const Key('save-status'), style: Theme.of(context).textTheme.bodySmall),
                if (_uploadProgress != null) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: _uploadProgress),
                  Text('Uploading photo ${(_uploadProgress! * 100).round()}%'),
                ],
                TextField(
                  controller: _title,
                  maxLength: JournalEntry.maxTitle,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  key: const Key('journal-body'),
                  controller: _body,
                  maxLines: null,
                  minLines: 10,
                  decoration: const InputDecoration(hintText: 'Write freely. Only you can read this.', border: OutlineInputBorder()),
                ),
                if (_imageUrl != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(_imageUrl!, errorBuilder: (_, _, _) => const Text('Photo could not be loaded.')),
                  ),
                ],
              ],
            ),
    );
  }
}
