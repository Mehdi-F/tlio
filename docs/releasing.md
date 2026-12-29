# Tests, releases and the signing key

**Pushing to `main` puts the app online.** The site is updated and a new APK is
published, with nothing else to confirm. Work on a branch, wait for its checks to
pass, then merge.

## What runs, and when

| Workflow | When | What it does |
| --- | --- | --- |
| `ci.yml` (CI) | Every push outside `main`, and pull requests | Analysis, tests, site build, Android build, and the Firestore rules. Warns if `pubspec.lock` is out of date |
| `screens.yml` (Screens) | By hand | Pictures of the main screens with sample data, and the built site opened in Chrome |
| `deploy.yml` (Deploy to GitHub Pages) | Push to `main` | Tests, then builds the site and publishes it on the `gh-pages` branch |
| `release-apk.yml` (Android APK) | Push to `main`, or by hand | Tests, builds and signs the APK, checks its signature, publishes the release `build-N` |

A failing test stops both the site and the APK from being published.

For a change that only touches the documentation, add `[skip ci]` to the last
commit message: nothing is rebuilt.

To try an APK before merging, run **Android APK** by hand on the branch (*Actions →
Android APK → Run workflow*). Its release stays a draft: only those who can write
to the repository see it.

Flutter is fixed at 3.38.5 in the four workflows, and Java at 21 where Android is
built. When changing the version, change it everywhere. The rules have their own
Java, the one Firebase's emulator asks for.

## Secrets

In *Settings → Secrets and variables → Actions* on GitHub:

| Secret | Used for |
| --- | --- |
| `GOOGLE_BOOKS_API_KEY` | Google Books, on the site only |
| `TLIO_KEYSTORE_B64` | The signing key file, as base64 text |
| `TLIO_KEYSTORE_PASSWORD` | Its password |

`ci/read_signing_key.sh` reads the last two. It forgives spaces and line breaks
added when pasting from a phone, and says which of the two is wrong without ever
printing them.

## The signing key

Android only installs an update signed with the same key as the version already on
the phone. So:

- **Keep the key file and its password somewhere safe, outside GitHub.** GitHub
  never shows a secret again. If the key is lost, everyone has to uninstall the app
  and install it again.
- Builds made on a computer use its debug key, and do not install over a release.

Google sign-in on Android only works for signatures Firebase knows. The key's
SHA-1 fingerprint is:

```
CE:DE:1A:35:1A:2E:AF:DB:18:0C:BD:ED:40:5B:9A:B9:EB:D5:FB:8E
```

It is declared in *Firebase console → Project settings → Your apps → Android app
(`com.example.tlio`)*.

## If something goes wrong

| What you see | Where to look |
| --- | --- |
| The browser opens to sign in on Android | The phone's Google window failed. The usual reason is a signature missing from Firebase |
| Every book is "Titre indisponible" | Google Books refuses the key: check that the Books API is enabled for it |
| "App not installed" when updating | The APK is signed with another key |
| "Signing key" fails in the workflow | Its message names the secret to paste again |
| Friends stay empty, or following fails | The rules published in Firebase are older than the app (see [readers.md](readers.md)) |
| The site still shows the old version | Close its tabs and open it again: the browser had kept the old files |

## Tests

```
flutter test
```

- `test/`: rules, services and the layout of spines.
- `test/screens/`: the real app with sample data. Launch, offline changes, undo,
  volumes, readers, the opening.
- `tool/rules_check/`: the Firestore rules (see [readers.md](readers.md)).

`test_screens/harness.dart` provides the app with sample books and services that
stay in memory. Start from it for a new screen test. Its covers were drawn for the
occasion, and its books are in the public domain or made up.

`test_screens/` also draws the main screens into `test_screens/goldens/`, which git
does not keep:

```
flutter test --update-goldens test_screens/
```

The **Screens** workflow does the same and writes the pictures in its log as base64
text. Its second job opens the built site in Chrome (`tool/web_check/check.mjs`).
