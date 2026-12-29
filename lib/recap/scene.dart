import 'package:flutter/painting.dart';

import '../sound/soundtrack.dart';
import 'recap_story.dart';
import 'recap_words.dart';
import 'stage.dart';

/// One scene of the film: what is on screen at any time, and what is heard.
abstract class RecapScene {
  final RecapStory story;

  const RecapScene(this.story);

  RecapWords get words => story.words;

  /// In seconds.
  double get duration;

  /// The colour of the buttons over it.
  Color get ink => const Color(0xFFFFFFFF);

  /// The scene in a sentence, for those who don't see it.
  String get says;

  List<Cue> get cues;

  void paint(Stage s, double t);

  /// Whatever takes too long to be done at each frame.
  Future<void> prepare() async {}

  void dispose() {}

  /// The large figure at the top left, and the lines beside or under it.
  static const headline = 82.0, headlineY = 134.0;
}
