import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/localization_context.dart';
import '../models/reader.dart';
import '../providers/readers_provider.dart';
import '../theme/app_theme.dart';

String readerName(BuildContext context, Reader reader) => reader.name ?? context.tr('friends.unnamed');

/// Says so when a change between readers is refused. It is not waited for:
/// offline, it only completes once the connection is back.
void saveFollow(BuildContext context, Future<void> change) {
  final messenger = ScaffoldMessenger.of(context), failed = context.tr('friends.failed');
  unawaited(change.catchError((Object e) {
    debugPrint('Follow change refused: $e');
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }));
}

class ReaderAvatar extends StatelessWidget {
  final String? photoUrl;
  final double radius;

  const ReaderAvatar({super.key, required this.photoUrl, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: context.colorSurfaceVariant,
      backgroundImage: url == null ? null : CachedNetworkImageProvider(url),
      child: url == null ? Icon(Icons.person, color: context.colorTextSecondary, size: radius) : null,
    );
  }
}

/// Follows, asks, withdraws or stops, depending on where things stand.
class FollowButton extends StatelessWidget {
  final Reader reader;

  /// Next to a button that matters more.
  final bool quiet;

  const FollowButton({super.key, required this.reader, this.quiet = false});

  Future<void> _stop(BuildContext context) async {
    final readers = context.read<ReadersProvider>(), name = readerName(context, reader);
    // Coming back to a private profile takes a new request.
    if (reader.isPrivate) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.tr('friends.stopTitle').replaceAll('{name}', name)),
          content: Text(context.tr('friends.stopPrivate')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: Text(context.tr('common.cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(context.tr('friends.stop'))),
          ],
        ),
      );
      if (sure != true || !context.mounted) return;
    }
    saveFollow(context, readers.unfollow(reader));
  }

  @override
  Widget build(BuildContext context) {
    final readers = context.watch<ReadersProvider>();
    return switch (readers.followState(reader)) {
      FollowState.none => (quiet ? OutlinedButton.new : FilledButton.new)(
          onPressed: () => saveFollow(context, readers.follow(reader)),
          child: Text(context.tr(reader.isPrivate ? 'friends.ask' : 'friends.follow')),
        ),
      FollowState.asked => OutlinedButton(
          onPressed: () => saveFollow(context, readers.unfollow(reader)),
          child: Text(context.tr('friends.withdraw')),
        ),
      FollowState.following => OutlinedButton.icon(
          onPressed: () => _stop(context),
          icon: const Icon(Icons.check, size: 18),
          label: Text(context.tr('friends.following')),
        ),
    };
  }
}
