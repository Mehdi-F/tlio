# How the app works

```
lib/
  main.dart        providers, sign-in gate, what lives as long as a session
  screens/         one file per screen
  shelf/           everything that looks like a library (see shelves.md)
  recap/           the film of the year (see recap.md)
  sound/           what it sounds like
  widgets/         the other shared pieces
  logic/           rules without any screen: progress, volumes, goal, recap
  models/          what is stored, and what the catalogues answer
  providers/       state shared by the screens
  services/        Firebase, Google Books, AniList, the cache
  l10n/            every sentence, in French and English
```

## Where data lives

**Firestore** holds what belongs to the reader:

| Path | Content |
| --- | --- |
| `users/{uid}` | Name, email, photo, yearly reading goals |
| `users/{uid}/library/{type}_{sourceId}` | One title: progress, dates, favourite |

A title is stored without its name or cover: only its id in the catalogue, and
what the reader did with it. `LibraryItem` is the only place that reads and
writes this format. A document that can't be read is skipped, the others show.

Four fields deserve a word:

- `pagesTotal` is the number of pages of the reader's own edition. It wins over
  the catalogue's.
- `finishedAt` is when the last page was entered, for books finished since version 2.1.
- `volumesOwn` is the number of volumes of the reader's own edition, if they gave it.
- `volumeReadAt` maps each volume read to its date. `volumesRead` is its size,
  written in the same operation so that they never disagree.

`firestore.rules` is not in the repository, because it lists the accounts
allowed in. It is deployed with `firebase deploy --only firestore:rules`.

**The device** keeps the catalogues' answers (`ApiCache`): files on Android,
IndexedDB on the web. What is there is used at once, however old. If it is past
its age limit, it is fetched again in the background, and the screens only
change if the answer did. `SharedPreferences` keeps the settings, and the colours
read from each cover.

## From launch to the first shelf

1. The opening starts on a bare wall, which Android and the web page already
   show before Flutter does.
2. Meanwhile, `LibraryProvider` listens to the library. Until its first answer,
   `isLoaded` is false: an empty list then says nothing, and no screen may claim
   that the library is empty.
3. `TitlesProvider` looks up names, covers and page counts, once for every
   screen. Manga are asked for fifty at a time, because AniList only accepts a
   few dozen requests a minute.
4. The books of the opening take their place on the shelf.

## Changing something

The screen changes first, the write follows and nobody waits for it: offline,
Firestore only completes a write once the connection is back. `LibraryEdits`
does this for the title pages. If a write really fails, a message says so.

Marking a volume must not make its series jump to the top from under the finger:
`ShelfOrder` keeps the order of a tab until it is opened again.

## Signing in

On the web, a Google window. On Android, the phone's own account window
(`NativeGoogleSignIn`), which needs the app's signature to be declared in
Firebase. If it can't open, the browser takes over, as before.

## How many volumes

The number the reader gave for their edition wins (`volumesOwn`). Otherwise
`MangaService.volumesOut` looks, in this order:

1. in `volumesOfParts`, for the parts of Pokémon Adventures, which no catalogue
   counts;
2. at AniList, which only knows the number once a series is over;
3. at [MangaBaka](https://mangabaka.org/), which counts the volumes as they come
   out. It is asked by AniList number, so there is no guessing from titles. Its
   answer is kept two days, and it is credited in the settings, as it asks.

The covers of the volumes come from MangaBaka too (`volumeCovers`): all from the same
edition, the Japanese one unless it has fewer than half of them. A few requests at a
time (`Turnstile`), and never in the way: the volumes join the shelf when they come.

A series that goes on (`ongoing`) is never finished, only caught up with: the shelf
then keeps a place for the next volume.

## Google Books and its keys

Google refuses anonymous requests, so there is always a key:

- the site is built with the `GOOGLE_BOOKS_API_KEY` secret, which only works from
  the site's address;
- Android uses the Firebase project's key, for which the Books API is enabled.

Google Books sometimes answers 503 for no reason: requests are tried again
several times. An ISBN it doesn't know is looked up at Open Library, then at the
BnF, and the title found is searched for.
