import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/localization_context.dart';
import '../logic/progress.dart';
import '../models/library_item.dart';
import '../providers/library_provider.dart';
import '../providers/titles_provider.dart';
import '../screens/book_detail_screen.dart';
import '../screens/manga_detail_screen.dart';
import '../theme/app_theme.dart';
import 'app_page_route.dart';

class _Candidate {
  final LibraryItem item;
  final TitleInfo info;

  _Candidate(this.item, this.info);

  String get title => info.title;
  String? get coverUrl => info.coverUrl;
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
    Navigator.of(context).pop();
    Navigator.of(context).push(appRoute(
      builder: (_) =>
          pick.item.type == 'manga' ? MangaDetailScreen(libraryItem: pick.item) : BookDetailScreen(libraryItem: pick.item),
    ));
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
            Text(context.tr('surprise.title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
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
                height: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: pick.coverUrl != null
                      ? CachedNetworkImage(
                          imageUrl: pick.coverUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => Container(
                            color: context.colorSurfaceVariant,
                            alignment: Alignment.center,
                            child: Icon(
                              pick.item.type == 'manga' ? Icons.auto_stories : Icons.menu_book,
                              color: context.colorTextSecondary,
                              size: 48,
                            ),
                          ),
                        )
                      : Container(
                          color: context.colorSurfaceVariant,
                          alignment: Alignment.center,
                          child: Icon(
                            pick.item.type == 'manga' ? Icons.auto_stories : Icons.menu_book,
                            color: context.colorTextSecondary,
                            size: 48,
                          ),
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
