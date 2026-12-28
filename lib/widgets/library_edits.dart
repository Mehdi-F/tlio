import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/localization_context.dart';
import '../models/library_item.dart';
import '../providers/auth_provider.dart';
import '../services/library_service.dart';

/// Changing a title from its page.
///
/// The screen always changes first, and the write follows. Waiting for the
/// write made buttons do nothing offline, where it only completes once the
/// connection is back, and lost taps made in quick succession.
mixin LibraryEdits<W extends StatefulWidget> on State<W> {
  /// The title as shown, or null while it isn't in the library.
  LibraryItem? item;

  LibraryService get library => context.read<LibraryService>();
  String get uid => context.read<AuthProvider>().user!.uid;

  /// Adds the title of this page, by calling [add].
  LibraryItem addItem();

  LibraryItem ensureAdded() => item ?? addItem();

  LibraryItem add({
    required String sourceId,
    required String type,
    required String source,
    int? pagesTotal,
    int? volumesTotal,
  }) {
    final added = library.addToLibrary(
      uid: uid,
      sourceId: sourceId,
      type: type,
      source: source,
      pagesTotal: pagesTotal,
      volumesTotal: volumesTotal,
    );
    save(added.saved);
    setState(() => item = added.item);
    return added.item;
  }

  void toggleFavorite() {
    final current = ensureAdded();
    final favorite = !current.favorite;
    setState(() => item = current.copyWith(favorite: favorite, favoritedAt: DateTime.now()));
    save(library.toggleFavorite(uid: uid, docId: current.docId, favorite: favorite));
  }

  /// Takes the title out of the library, with a way back: its whole progress
  /// goes with it.
  void remove() {
    final removed = item;
    if (removed == null) return;
    final library = this.library, uid = this.uid;
    final messenger = ScaffoldMessenger.of(context);
    save(library.removeFromLibrary(uid: uid, docId: removed.docId));
    messenger.showSnackBar(SnackBar(
      content: Text(context.tr('detail.removed')),
      action: SnackBarAction(
        label: context.tr('common.undo'),
        onPressed: () => unawaited(library.put(uid: uid, item: removed).catchError((Object _) {})),
      ),
    ));
    Navigator.of(context).maybePop();
  }

  /// Keeps an eye on a write without waiting for it.
  void save(Future<void> write) {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('common.saveFailed');
    unawaited(write.catchError((Object e) {
      debugPrint('Write failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }));
  }
}
