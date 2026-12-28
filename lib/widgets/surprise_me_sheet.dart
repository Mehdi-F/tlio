import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../providers/titles_provider.dart';
import '../shelf/cover.dart';
import '../shelf/pulled_book.dart';
import '../theme/app_theme.dart';

class _Candidate {
  final LibraryItem item;
  final TitleInfo info;

  _Candidate(this.item, this.info);

  String get title => info.title;
}

/// Meant to bring out something untouched: anything already started is left
/// out, not only what is finished. Favourites count double.
void showSurpriseMeSheet(BuildContext context) {
  final titles = context.read<TitlesProvider>();
  final candidates = [
    for (final i in context.read<LibraryProvider>().items)
      if (!isStarted(i))
        if (titles[i] case final info?) _Candidate(i, info),
  ];
  showModalBottomSheet(
    context: context,
    backgroundColor: context.colorSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _SurpriseSheet(pool: [...candidates, ...candidates.where((c) => c.item.favorite)]),
  );
}

class _SurpriseSheet extends StatefulWidget {
  final List<_Candidate> pool;

  const _SurpriseSheet({required this.pool});

  @override
  State<_SurpriseSheet> createState() => _SurpriseSheetState();
}

class _SurpriseSheetState extends State<_SurpriseSheet> {
  late _Candidate? _pick = widget.pool.isEmpty ? null : widget.pool[Random().nextInt(widget.pool.length)];

  void _reroll() {
    final candidates = widget.pool.where((c) => c.item.docId != _pick?.item.docId).toList();
    if (candidates.isEmpty) return;
    setState(() => _pick = candidates[Random().nextInt(candidates.length)]);
  }

  void _open() {
    final pick = _pick;
    if (pick == null) return;
    // This sheet is gone once closed: the page opens from what is under it.
    final below = Navigator.of(context)..pop();
    openItem(below.context, pick.item, pick.info, fly: false);
  }

  @override
  Widget build(BuildContext context) {
    final pick = _pick;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.tr('surprise.title'), style: displayStyle(23)),
            const SizedBox(height: 20),
            if (pick == null)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(context.tr('surprise.empty'), style: TextStyle(color: context.colorTextSecondary)),
                ),
              )
            else ...[
              SizedBox(
                width: 147,
                height: 220,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: CoverFront(
                    key: ValueKey(pick.item.docId),
                    url: pick.info.coverUrl,
                    title: pick.info.title,
                    author: pick.info.author,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                pick.title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: pick == null ? null : _open, child: Text(context.tr('surprise.open'))),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(onPressed: pick == null ? null : _reroll, child: Text(context.tr('surprise.reroll'))),
            ),
          ],
        ),
      ),
    );
  }
}
