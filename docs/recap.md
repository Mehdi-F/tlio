# The yearly recap

From December 26 to the end of January, the profile opens the recap: a film of about a
minute, with sound, made of the books and volumes read that year. It is played like a
story: a tap on the right skips ahead, one on the left goes back.

| Scene | What it says |
| --- | --- |
| `LoanCardScene` | the year, stamped month by month on a library card |
| `BookcaseScene` | how much was read each month, and the best one |
| `PileScene` | the pages turned, and the height of the pile, in cats |
| `ThickBookScene` | the thickest book (left out without any book) |
| `MangaPageScene` | the volumes read and the main series (left out without manga) |
| `CardDrawerScene` | every title, one card each |
| `ClosingScene` | the figures, the goal, and a place for next year |

## From the library to the screen

1. `computeYearRecap` (`lib/logic/year_recap.dart`) sorts out what was finished. A book
   counts in the year of `finishedOn`: the day its last page was entered (`finishedAt`),
   or the last change made to it for those finished before version 2.1. A volume counts
   in the year it was marked as read.
2. `RecapStory.prepare` loads the covers, for five seconds at most, and draws each spine
   once, standing and lying, with the painters of the shelves.
3. `RecapFilm` plays the scenes. Each one (`RecapScene`) draws what is on screen at a
   given time, from scratch: nothing depends on the frame before, so the film can be
   paused, or shown at any instant.

`Stage` holds what scenes draw with. They have the size of the screen between the status
and navigation bars; backgrounds go on under those, by `top` and `bottom`.

When the system asks for reduced motion, each scene shows its last picture and there is
no sound.

## Sound

`tool/sounds/make_sounds.mjs` makes eleven short sounds from scratch. A scene lists when
it needs which (`cues`), from the same timings as its picture, and `soundtrack` mixes
them into one track. `FilmSound` has two players: while one plays a scene, the other
gets the next one ready.

## Looking at it without a phone

The `Screens` workflow draws several instants of each scene
(`test_screens/screens_test.dart`) and prints how long a frame takes.
