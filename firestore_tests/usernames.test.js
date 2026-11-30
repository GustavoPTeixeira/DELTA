// Security rules tests for unique usernames (BL-02).
// Run from the project root: npm --prefix firestore_tests test

import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

let env;

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const profile = (uid, username) => ({
  uid,
  name: `User ${uid}`,
  username,
  email: `${uid}@delta.edu`,
  role: 'student',
  createdAt: serverTimestamp(),
});

// What AuthService.register does: profile + username in one batch.
const signUp = (uid, username, usernameDoc = { uid }) => {
  const firestore = db(uid);
  const batch = writeBatch(firestore);
  batch.set(doc(firestore, 'users', uid), profile(uid, username));
  batch.set(doc(firestore, 'usernames', username), usernameDoc);
  return batch.commit();
};

// What AuthService.updateUserProfile does: profile + new name + free the old one.
const rename = (uid, from, to) => {
  const firestore = db(uid);
  const batch = writeBatch(firestore);
  batch.update(doc(firestore, 'users', uid), { username: to });
  batch.set(doc(firestore, 'usernames', to), { uid });
  batch.delete(doc(firestore, 'usernames', from));
  return batch.commit();
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-delta',
    firestore: {
      // RULES_FILE lets you run the suite against another version of the rules.
      rules: readFileSync(process.env.RULES_FILE ?? new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  // An existing student 'ana', written as an admin would (bypassing the rules).
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    await setDoc(doc(admin, 'users', 'ana'), { ...profile('ana', 'ana'), createdAt: Timestamp.now() });
    await setDoc(doc(admin, 'usernames', 'ana'), { uid: 'ana' });
  });
});

after(async () => {
  await env.cleanup();
});

describe('Scenario 3 / TC05: a username can only be taken once', () => {
  test('signing up with a free username works', async () => {
    await assertSucceeds(signUp('maria', 'maria'));
  });

  test('signing up with a taken username is denied', async () => {
    await assertFails(signUp('joao', 'ana'));
  });

  test("overwriting someone else's username is denied", async () => {
    await assertFails(setDoc(doc(db('joao'), 'usernames', 'ana'), { uid: 'joao' }));
  });

  test('two sign-ups racing for the same username: only one wins', async () => {
    const results = await Promise.allSettled([signUp('joao', 'joao'), signUp('pedro', 'joao')]);
    assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
  });
});

describe('profile and username must match', () => {
  test('a profile without its username document is denied', async () => {
    await assertFails(setDoc(doc(db('maria'), 'users', 'maria'), profile('maria', 'maria')));
  });

  test('a username document without a matching profile is denied', async () => {
    await assertFails(setDoc(doc(db('maria'), 'usernames', 'maria'), { uid: 'maria' }));
  });

  test("reserving a username for someone else's uid is denied", async () => {
    await assertFails(signUp('maria', 'maria', { uid: 'ana' }));
  });

  test('a username document with extra fields (like the e-mail) is denied', async () => {
    await assertFails(signUp('maria', 'maria', { uid: 'maria', email: 'maria@delta.edu' }));
  });
});

describe('who can read usernames', () => {
  test('a visitor can check whether one username is taken', async () => {
    await assertSucceeds(getDoc(doc(db(null), 'usernames', 'ana')));
  });

  test('a visitor cannot list usernames', async () => {
    await assertFails(getDocs(collection(db(null), 'usernames')));
  });
});

describe('freeing a username', () => {
  test("nobody can delete someone else's username", async () => {
    await assertFails(deleteDoc(doc(db('joao'), 'usernames', 'ana')));
  });

  test('the owner cannot free the username their profile still uses', async () => {
    await assertFails(deleteDoc(doc(db('ana'), 'usernames', 'ana')));
  });
});

describe('Scenario 5 / TC09: changing the username', () => {
  test('ana can rename to ana.souza in one batch', async () => {
    await assertSucceeds(rename('ana', 'ana', 'ana.souza'));
  });

  test('after the rename, someone else can take the old name', async () => {
    await rename('ana', 'ana', 'ana.souza');
    await assertSucceeds(signUp('maria', 'ana'));
  });

  test("renaming to someone else's username is denied", async () => {
    await signUp('maria', 'maria');
    await assertFails(rename('ana', 'ana', 'maria'));
  });

  test('changing the profile username without reserving the new one is denied', async () => {
    await assertFails(updateDoc(doc(db('ana'), 'users', 'ana'), { username: 'ana.souza' }));
  });
});
