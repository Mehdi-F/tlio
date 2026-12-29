import 'package:flutter/widgets.dart';

import '../l10n/localization_context.dart';

/// What the film says, in the reader's language. Taken once: the scenes have
/// no context of their own.
class RecapWords {
  RecapWords(BuildContext context, this.year)
      : _tr = context.tr,
        _count = context.trCount,
        _number = context.number,
        french = context.currentLanguage == 'fr' {
    months = _tr('recap.months').split(',');
    stamps = _tr('recap.stamps').split(',');
  }

  final int year;
  final bool french;
  final String Function(String key) _tr;
  final String Function(String key, int n) _count;
  final String Function(int n) _number;

  /// From January, as written at the start of a line.
  late final List<String> months;

  /// The same, as short as on a date stamp.
  late final List<String> stamps;

  String operator [](String key) => _tr('recap.$key').replaceAll('{year}', '$year');
  String number(int n) => _number(n);

  /// The two lines that go beside the total.
  List<String> thingsRead(int n, {required bool books, required bool volumes}) =>
      _count('recap.${books && volumes ? 'both' : books ? 'onlyBooks' : 'onlyVolumes'}', n).split('|');

  String books(int n) => _count('recap.books', n);
  String volumes(int n) => _count('recap.volumes', n);
  String pages(int n) => _count('recap.pages', n);

  /// The unit alone, for a figure written apart.
  String unit(String key, int n) => _count('recap.$key', n).replaceFirst(_number(n), '').trim();

  String get manga => _tr('recap.manga');
  String mangaVolumes(int n) => _count('recap.mangaVolumes', n);
  String volume(int n) => _tr('manga.volume').replaceAll('{n}', '$n').toLowerCase();

  String bestMonth(int month, int n) =>
      this['bestMonth'].replaceAll('{month}', months[month]).replaceAll('{n}', number(n));

  /// [height] in centimetres; a cat sits forty high.
  String cats(double height) {
    final n = (height / 40 * 10).round() / 10;
    final text = n.toStringAsFixed(1);
    return _tr(n < 2 ? 'recap.cat' : 'recap.cats').replaceAll('{n}', french ? text.replaceAll('.', ',') : text);
  }

  String _inSentence(String month) => french ? month.toLowerCase() : month;

  String readIn(int month) => this['readIn'].replaceAll('{month}', _inSentence(months[month]));

  String readBetween(List<int> all) {
    final first = all.reduce((a, b) => a < b ? a : b), last = all.reduce((a, b) => a > b ? a : b);
    if (first == last) return this['readAllIn'].replaceAll('{month}', _inSentence(months[first]));
    return this['readBetween']
        .replaceAll('{a}', _inSentence(months[first]))
        .replaceAll('{b}', _inSentence(months[last]))
        // Lus d'avril à juin.
        .replaceAllMapped(RegExp('de (?=[ao])'), (m) => french ? 'd’' : m[0]!);
  }

  /// `Tomes 4 à 9`, or how many when some are missing.
  String volumeRange(List<int> numbers) {
    final first = numbers.first, last = numbers.last;
    if (numbers.length == 1) return _tr('manga.volume').replaceAll('{n}', '$first');
    if (last - first + 1 != numbers.length) return volumes(numbers.length);
    return this['volumeRange'].replaceAll('{a}', '$first').replaceAll('{b}', '$last');
  }

  String goal(int goal, int done) => this[done >= goal ? 'goalReached' : 'goalMissed']
      .replaceAll('{goal}', number(goal))
      .replaceAll('{n}', number(done));

  String signed(String reader) => this['signed'].replaceAll('{name}', reader);
  String series(int n) => _count('recap.series', n);
  String more(int n) => _count('recap.more', n);
}
