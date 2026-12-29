// Tries what each reader may and may not do, on Firebase's own emulator.
//   npm ci && npm test
import { after, before, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where, writeBatch } from 'firebase/firestore';

let env;
const people = { ana: 'camille@example.com', bo: 'alex@example.com', cy: 'dominique@example.com', eve: 'eve@example.com' };
const signedIn = (uid, email, provider) =>
  env.authenticatedContext(uid, { email, email_verified: false, firebase: { sign_in_provider: provider } }).firestore();
const as = (uid) => signedIn(uid, people[uid], 'google.com');
const nobody = () => env.unauthenticatedContext().firestore();
const library = (db, uid) => getDocs(collection(db, 'users', uid, 'library'));
const follow = (from, to, accepted) => ({ from, to, accepted, at: serverTimestamp() });
const pair = (db, from, to) => doc(db, 'follows', `${from}_${to}`);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-tlio',
    firestore: { host: '127.0.0.1', port: 8787, rules: readFileSync(new URL('../../firestore.rules.example', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());

// Ana's profile is private, Bo's and Cy's are public. Bo's comes from an
// earlier version, which knew nothing of this.
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await setDoc(doc(db, 'users/ana'), { displayName: 'Ana', private: true });
    await setDoc(doc(db, 'users/bo'), { displayName: 'Bo' });
    await setDoc(doc(db, 'users/cy'), { displayName: 'Cy', private: false });
    for (const uid of ['ana', 'bo', 'cy']) await setDoc(doc(db, `users/${uid}/library/book_1`), { pagesRead: 10 });
  });
});
const given = (from, to, accepted) => env.withSecurityRulesDisabled((c) => setDoc(pair(c.firestore(), from, to), follow(from, to, accepted)));

test('strangers see nothing', async () => {
  for (const db of [nobody(), as('eve')]) {
    await assertFails(getDoc(doc(db, 'users/bo')));
    await assertFails(getDocs(collection(db, 'users')));
    await assertFails(library(db, 'bo'));
  }
  await assertFails(setDoc(doc(as('eve'), 'users/eve'), { displayName: 'Eve' }));
  // Somebody claiming an address that isn't theirs.
  await assertFails(library(signedIn('eve', people.bo, 'password'), 'cy'));
  await assertFails(setDoc(pair(as('eve'), 'eve', 'bo'), follow('eve', 'bo', true)));
});

test('everybody reads and writes their own library', async () => {
  await assertSucceeds(library(as('ana'), 'ana'));
  await assertSucceeds(setDoc(doc(as('ana'), 'users/ana/library/book_2'), { pagesRead: 1 }));
  await assertSucceeds(deleteDoc(doc(as('ana'), 'users/ana/library/book_1')));
});

test('nobody writes in the library or the profile of another', async () => {
  await assertFails(setDoc(doc(as('bo'), 'users/cy/library/book_2'), { pagesRead: 1 }));
  await assertFails(deleteDoc(doc(as('bo'), 'users/cy/library/book_1')));
  await assertFails(updateDoc(doc(as('bo'), 'users/ana'), { private: false }));
});

test('readers know of each other, and see public libraries', async () => {
  await assertSucceeds(getDocs(collection(as('bo'), 'users')));
  await assertSucceeds(library(as('bo'), 'cy'));
  await assertSucceeds(library(as('ana'), 'bo'));
});

test('a private library opens once accepted, and closes again', async () => {
  await assertFails(library(as('bo'), 'ana'));
  await assertFails(getDoc(doc(as('bo'), 'users/ana/library/book_1')));
  await assertSucceeds(setDoc(pair(as('bo'), 'bo', 'ana'), follow('bo', 'ana', false)));
  await assertFails(library(as('bo'), 'ana'));
  await assertSucceeds(updateDoc(pair(as('ana'), 'bo', 'ana'), { accepted: true }));
  await assertSucceeds(library(as('bo'), 'ana'));
  // Not for the others.
  await assertFails(library(as('cy'), 'ana'));
  await assertSucceeds(deleteDoc(pair(as('ana'), 'bo', 'ana')));
  await assertFails(library(as('bo'), 'ana'));
});

test('nobody lets themselves in', async () => {
  await assertFails(setDoc(pair(as('bo'), 'bo', 'ana'), follow('bo', 'ana', true)));
  await given('bo', 'ana', false);
  await assertFails(updateDoc(pair(as('bo'), 'bo', 'ana'), { accepted: true }));
  await assertFails(setDoc(pair(as('bo'), 'bo', 'ana'), follow('bo', 'ana', true)));
  await assertFails(updateDoc(pair(as('cy'), 'bo', 'ana'), { accepted: true }));
  // Nor with a document that doesn't say what its name does.
  await assertFails(setDoc(pair(as('bo'), 'bo', 'ana'), follow('bo', 'cy', true)));
  await assertFails(setDoc(doc(as('bo'), 'follows/anything'), follow('bo', 'cy', true)));
  await assertFails(setDoc(pair(as('cy'), 'bo', 'ana'), follow('bo', 'ana', false)));
});

test('a public profile is followed at once, and can be left', async () => {
  await assertSucceeds(setDoc(pair(as('ana'), 'ana', 'cy'), follow('ana', 'cy', true)));
  await assertSucceeds(setDoc(pair(as('ana'), 'ana', 'bo'), follow('ana', 'bo', true)));
  await assertSucceeds(deleteDoc(pair(as('ana'), 'ana', 'cy')));
  await assertFails(setDoc(pair(as('ana'), 'ana', 'ana'), follow('ana', 'ana', true)));
});

test('a request can be withdrawn or turned down, by those two only', async () => {
  await given('bo', 'ana', false);
  await assertFails(deleteDoc(pair(as('cy'), 'bo', 'ana')));
  await assertSucceeds(deleteDoc(pair(as('bo'), 'bo', 'ana')));
  await given('bo', 'ana', false);
  await assertSucceeds(deleteDoc(pair(as('ana'), 'bo', 'ana')));
});

test('everybody lists their own follows, not those of others', async () => {
  await given('bo', 'ana', true);
  const of = (db, side, uid) => getDocs(query(collection(db, 'follows'), where(side, '==', uid)));
  await assertSucceeds(of(as('bo'), 'from', 'bo'));
  await assertSucceeds(of(as('ana'), 'to', 'ana'));
  await assertFails(of(as('cy'), 'from', 'bo'));
  await assertFails(getDocs(collection(as('cy'), 'follows')));
});

test('opening a private profile accepts who was waiting', async () => {
  await given('bo', 'ana', false);
  const db = as('ana'), batch = writeBatch(db);
  batch.set(doc(db, 'users/ana'), { private: false }, { merge: true });
  batch.update(pair(db, 'bo', 'ana'), { accepted: true });
  await assertSucceeds(batch.commit());
  await assertSucceeds(library(as('cy'), 'ana'));
});

test('closing a public profile keeps those who already follow', async () => {
  await given('bo', 'cy', true);
  await assertSucceeds(setDoc(doc(as('cy'), 'users/cy'), { private: true }, { merge: true }));
  await assertSucceeds(library(as('bo'), 'cy'));
  await assertFails(library(as('ana'), 'cy'));
});
