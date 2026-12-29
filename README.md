# Tlio, The Library Is Open

A reading tracker for books, BD and manga, laid out like a library. It runs on
the web and on Android, from the same Flutter code.

- **Web:** https://mehdi-f.github.io/tlio/
- **Android:** download the latest `tlio-N.apk` from the
  [releases](https://github.com/Mehdi-F/tlio/releases/latest). Every version is
  signed with the same key, so it installs over the previous one.

You sign in with a Google account. Only the accounts listed in the Firestore
rules can use it. The library is stored in Firebase, so the site and the phone
always show the same thing. Books come from
[Google Books](https://developers.google.com/books), manga from
[AniList](https://anilist.co/), and volume counts and covers from
[MangaBaka](https://mangabaka.org/). The app is in French and English.

## What it does

**Livres**
- Three shelves: being read, to read, finished. A book is as thick as its number
  of pages, and coloured up to the page you have reached.
- Touch a book: it comes off the shelf, turns to show its cover, and you say
  where you are. If nobody knows how many pages it has, you give the number.
- A list view, with every title in full. BD have their own filter.

**Manga**
- One shelf per series. Touch a volume to mark it as read, along with those
  skipped just before it. The covers of the volumes spread over their spines.

**Explorer**
- Search by title, author or ISBN, or scan the barcode of a book.
- Sections to browse, with the covers facing out.

**Profil**
- The year's reading piled up, with room left for your goal.
- Favourites, a random pick, and a comparison with another reader.
- The other readers: their libraries, and who follows whom. A private profile only
  opens to those it accepts.
- At the end of the year, a recap: a short film made of what you read.

Everything you do shows at once, even offline, and is sent when the connection
comes back.

## Run it on your computer

You need [Flutter](https://flutter.dev/) 3.38.5, the version the builds use.

```powershell
flutter pub get

flutter run                                    # on a connected device
./scripts/build.ps1 -Target apk -Install       # release APK, installed with adb
./scripts/build.ps1 -Target web                # release site, in build/web
```

The script reads a Google Books key from `dart_define.json` (copy
`dart_define.example.json`), which git ignores. Without it, the app uses the
Firebase project's own key, which works too.

## Documentation

- [How the app works](docs/architecture.md)
- [Shelves, spines and the opening](docs/shelves.md)
- [Readers: who gets in, and who sees what](docs/readers.md)
- [The yearly recap](docs/recap.md)
- [Tests, releases and the signing key](docs/releasing.md)
