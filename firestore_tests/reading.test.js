// Security rules tests for the reading position (BL-09, 9e):
// users/{uid}/reading/{subjectId__textId}, behind the "Continue lendo" card.
// Run from the project root: npm --prefix firestore_tests test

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
} from 'firebase/firestore';

let env;

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

// One document per text: the ID joins the subject and the text.
const ID = 'lingua-portuguesa__nova-lingua-brasileira';

// Ana stopped at 38% of the TCC text, at the server's time.
const position = (overrides = {}) => ({
  subjectId: 'lingua-portuguesa',
  textId: 'nova-lingua-brasileira',
  textTitle: 'Nova língua brasileira',
  progress: 0.38,
  updatedAt: serverTimestamp(),
  ...overrides,
});

// users/{uid}/reading/{id}, as the user `as` (the owner by default; null = not logged in).
const reading = (uid, as = uid, id = ID) => doc(db(as), 'users', uid, 'reading', id);
const allReading = (uid, as = uid) => collection(db(as), 'users', uid, 'reading');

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
  // Existing users and Ana's saved position, written as an admin would.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    for (const [uid, role] of [['ana', 'student'], ['bia', 'student'], ['teacher', 'teacher']]) {
      await setDoc(doc(admin, 'users', uid), {
        uid, name: uid, username: uid, email: `${uid}@delta.edu`, role, createdAt: Timestamp.now(),
      });
    }
    await setDoc(doc(admin, 'users', 'ana', 'reading', ID), { ...position(), updatedAt: Timestamp.now() });
  });
});

after(async () => {
  await env.cleanup();
});

describe('saving the position', () => {
  test('a student saves where they stopped in a new text', async () => {
    const geometry = position({ subjectId: 'matematica', textId: 'geometria', textTitle: 'Geometria' });
    await assertSucceeds(setDoc(reading('ana', 'ana', 'matematica__geometria'), geometry));
  });

  test('reading the text again updates the same document', async () => {
    await assertSucceeds(setDoc(reading('ana'), position({ progress: 0.75 })));
  });

  test('a text read to the end saves 1 (100%)', async () => {
    await assertSucceeds(setDoc(reading('ana'), position({ progress: 1 })));
  });

  test("a student cannot save a position in someone else's account", async () => {
    await assertFails(setDoc(reading('ana', 'bia'), position()));
  });

  test('a visitor (not logged in) cannot save a position', async () => {
    await assertFails(setDoc(reading('ana', null), position()));
  });
});

describe('the position must be coherent', () => {
  test('an ID that does not match the subject and the text is denied', async () => {
    await assertFails(setDoc(reading('ana', 'ana', 'outro-texto'), position()));
  });

  for (const progress of [-0.1, 1.5]) {
    test(`a progress of ${progress} is denied (it goes from 0 to 1)`, async () => {
      await assertFails(setDoc(reading('ana'), position({ progress })));
    });
  }

  test('a progress that is not a number is denied', async () => {
    await assertFails(setDoc(reading('ana'), position({ progress: '38%' })));
  });

  test('a made-up date is denied (the most recent decides "Continue lendo")', async () => {
    await assertFails(setDoc(reading('ana'), position({ updatedAt: Timestamp.fromDate(new Date('2026-01-01')) })));
  });

  test('an extra field is denied', async () => {
    await assertFails(setDoc(reading('ana'), position({ grade: 10 })));
  });

  test('a position without the title is denied', async () => {
    const { textTitle, ...withoutTitle } = position();
    await assertFails(setDoc(reading('ana'), withoutTitle));
  });
});

describe('TC13: the position belongs only to the student', () => {
  test('a student reads their own positions', async () => {
    await assertSucceeds(getDocs(allReading('ana')));
  });

  test("a student cannot read another student's positions", async () => {
    await assertFails(getDocs(allReading('ana', 'bia')));
    await assertFails(getDoc(reading('ana', 'bia')));
  });

  test('an approved teacher cannot read them either (LGPD: not needed)', async () => {
    await assertFails(getDocs(allReading('ana', 'teacher')));
  });

  test('a student cannot delete a position', async () => {
    await assertFails(deleteDoc(reading('ana')));
  });
});
