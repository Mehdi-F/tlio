# Shelves, spines and the opening

The idea: a real library. A plain wall, wooden shelves with paper labels, and all
the colour coming from the books.

## Colours and letters

Everything is in `lib/theme/app_theme.dart`. Use `context.colorAccent` and the
like, which follow the light or dark theme. `AppColors.accent` alone is for the
recap, always dark.

| | Light | Dark |
| --- | --- | --- |
| Wall | `#DDE3E5` | `#1C2227` |
| Accent, a reading lamp's green | `#1F6B5A` | `#6CCDB2` |

Titles and figures are in Barlow Condensed (`displayStyle`), the rest in Barlow.
Spines also use DM Serif Display, Bitter and Josefin Sans, because no real shelf
has a single typeface. All are bundled, under the Open Font License.

## A spine

Catalogues have covers, never spines. Each one is made from its cover:

1. `SpineColors` reads the main colours of the cover, reduced to 24 by 36 pixels.
   They are kept on the device, so a spine is right from the first frame.
2. `SpineDesign` picks a style and a typeface from the title, always the same for
   the same book, and lays the title out.
3. `SpinePainter` draws it, with a light that makes it look rounded.

Rules to keep:

- **The title comes first.** It has a plain area of its own, in a colour with a
  contrast of at least 4.5 to 1. If it lacks room, the drawing goes, then the
  typeface becomes narrower, then the subtitle goes. It is never smaller than 12.
- **The colours are the cover's.** A spine is only white if its cover is.
- Thickness follows the number of pages (`spineThickness`), within limits that
  keep thin books readable and easy to touch.

Without a cover, a book is bound in cloth, its colour picked from its title.

## Covers

`CoverFront` shows a cover, `CoverBuilder` gives its picture to a painter. Google
is asked for 600 by 900 pixels: the address in its answers is that of a tiny
thumbnail. When that is all it has, `CoverSources` tries Open Library's picture of
the same edition. Browsers can't read Google's covers from another site, so the
web build starts with Open Library.

## Manga

`VolumePainter` spreads one picture over the volumes of a series. AniList has two:
the cover, upright, and a banner, very wide. `coverFits` picks the one the row
shows most of: the cover up to six volumes or so, the banner beyond. Always whole
pictures (`pictureSlot`): a series of sixty volumes repeats it every twelve or so.

## A book off its shelf

`openItem` and `openPreview` open a title's page from wherever it was touched.
The page builds a `PulledBook`, which starts at the exact place of the book,
showing its spine, and turns to its cover. The place on the shelf stays empty
meanwhile (`TakenOut`). It goes back with the arrow, the button or the phone's
gesture.

## The opening

`LaunchIntro` plays over the app while it loads: four books fall on a shelf, the
sign turns from "Closed" to "The Library Is Open", and the books move to where the
reader's own are (`IntroTargets`). If the library isn't ready, the sign waits up to
three seconds. A touch skips it, and it stands still when the phone asks for less
motion.

The same four books are the logo (`letter_books.dart`). The icon files in
`android/`, `web/` and `assets/icon/` were drawn from the same figures.
