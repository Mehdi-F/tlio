# Readers: who gets in, and who sees what

## Public or private

Everybody who uses Tlio appears in *Profil → Amis*, with their name and photo.
What the others see of their library depends on *Paramètres → Profil privé*:

| Profile | Who sees the library | Following |
| --- | --- | --- |
| Public, as it is at first | Every reader | At once |
| Private | Those whose request was accepted | After a request |

- Going private keeps those who already follow. They can be removed one by one.
- Going public accepts the requests that were waiting.
- Removing a follower, turning a request down and no longer following all delete
  the same document: a private library closes at once.

A mark on the *Profil* tab says that somebody is waiting for an answer.

`ReadersProvider` knows all of this for as long as the session lasts, and
`LinkService` reads and writes it.

## Two libraries side by side

*Sa bibliothèque → Comparer nos bibliothèques* puts together:

- what each has finished, in two piles as tall as they have titles;
- the books both have, with a marker on each side for how far each is, in their own
  edition;
- the manga both have, with a flag on the last volume each read;
- what one has and the other doesn't, with a button to add the other's.

`compareLibraries` works it all out, and `FriendComparisonScreen` draws it. A book
added from there stays where it is until the page is opened again.

## The rules

The app only shows what the rules allow: they are what protects a library.
`firestore.rules.example` has them in full, with made-up addresses. The real file,
`firestore.rules`, is ignored by git because it lists the accounts allowed in.

**A change of the rules is published before the app that needs it.** Either:

- in the [Firebase console](https://console.firebase.google.com/project/tlio-app/firestore/rules),
  paste the example, put the real addresses in it, then *Publish*;
- or copy the example to `firestore.rules`, put the addresses in it, and run
  `firebase deploy --only firestore:rules`.

`tool/rules_check/check.mjs` tries what each reader may and may not do, on
Firebase's own emulator. It runs at each push, and by hand with Java 25 and Node 24:

```
cd tool/rules_check
npm ci
npm test
```

## Adding somebody

1. Add the address of their Google account to the list in the rules, in lowercase,
   and publish. It doesn't have to be a Gmail one, but it has to be the account's
   main address: the one the phone shows when choosing an account.
2. Send them the site's address, or the APK.

They can sign in without step 1, but see nothing and save nothing. To take somebody
out, remove their address: their library stays in Firebase, out of reach.
