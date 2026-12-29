import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/library_item.dart';

class LibraryService {
  final FirebaseFirestore _firestore;

  LibraryService({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _libraryRef(String uid) =>
      _firestore.collection('users').doc(uid).collection('library');

  // One malformed document used to fail the whole snapshot, so the library
  // stopped updating; it's now skipped on its own.
  Stream<List<LibraryItem>> watchLibrary(String uid) {
    return _libraryRef(uid).snapshots().map((snapshot) {
      final items = <LibraryItem>[];
      for (final doc in snapshot.docs) {
        try {
          items.add(LibraryItem.fromMap(doc.id, doc.data()));
        } catch (e) {
          debugPrint('Skipping library item ${doc.id}: $e');
        }
      }
      return items;
    });
  }

  // Every write below completes once the server has it, which offline means
  // when the connection is back. The library on screen is updated right away
  // though, so callers must not wait for these before moving on.

  /// The new item, ready to use, and the write that saves it.
  ({LibraryItem item, Future<void> saved}) addToLibrary({
    required String uid,
    required String sourceId,
    required String type,
    required String source,
    int? pagesTotal,
    int? volumesTotal,
  }) {
    final item = LibraryItem(
      docId: LibraryItem.buildDocId(sourceId: sourceId, type: type),
      sourceId: sourceId,
      type: type,
      source: source,
      status: 'reading',
      addedAt: DateTime.now(),
      pagesTotal: pagesTotal,
      volumesTotal: volumesTotal,
    );
    return (item: item, saved: put(uid: uid, item: item));
  }

  /// Writes [item] whole: a new one, or one put back after being removed.
  Future<void> put({required String uid, required LibraryItem item}) =>
      _libraryRef(uid).doc(item.docId).set(item.toMap());

  /// [finishedAt] is when the last page was read, or null if it hasn't been.
  Future<void> updateBookProgress({
    required String uid,
    required String docId,
    required int pagesRead,
    required DateTime? finishedAt,
  }) {
    return _libraryRef(uid).doc(docId).update({
      'pagesRead': pagesRead,
      'finishedAt': finishedAt?.toIso8601String() ?? FieldValue.delete(),
      'lastActivityAt': DateTime.now().toIso8601String(),
    });
  }

  /// The number of pages of the user's own edition.
  Future<void> setPagesTotal({required String uid, required String docId, required int pagesTotal}) {
    return _libraryRef(uid).doc(docId).update({'pagesTotal': pagesTotal});
  }

  /// The number of volumes of the reader's own edition, or null to go by the
  /// catalogue.
  Future<void> setVolumesOwn({required String uid, required String docId, required int? volumes}) {
    return _libraryRef(uid).doc(docId).update({'volumesOwn': volumes ?? FieldValue.delete()});
  }

  /// Records volumes as read on a date, or unrecords them (null).
  /// [volumesRead] is the resulting count: all of it goes in the same write,
  /// so that they can't drift apart.
  Future<void> markVolumes({
    required String uid,
    required String docId,
    required Map<int, DateTime?> volumes,
    required int volumesRead,
  }) {
    return _libraryRef(uid).doc(docId).update({
      for (final e in volumes.entries)
        'volumeReadAt.${e.key}': e.value?.toIso8601String() ?? FieldValue.delete(),
      'volumesRead': volumesRead,
      'lastActivityAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> setStatus({required String uid, required String docId, required String status}) {
    return _libraryRef(uid).doc(docId).update({'status': status});
  }

  Future<void> toggleFavorite({required String uid, required String docId, required bool favorite}) {
    return _libraryRef(uid).doc(docId).update({
      'favorite': favorite,
      'favoritedAt': favorite ? DateTime.now().toIso8601String() : null,
    });
  }

  Future<void> removeFromLibrary({required String uid, required String docId}) {
    return _libraryRef(uid).doc(docId).delete();
  }
}
