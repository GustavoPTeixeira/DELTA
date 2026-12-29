// Security rules tests for the reading content (BL-08):
// subjects/{subjectId}/texts/{textId}/questions/{questionId}
// Since BL-12, subjects are written only by the seed.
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
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} from 'firebase/firestore';

let env;

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const SUBJECT = 'subjects/lingua-portuguesa';
const PUBLISHED = `${SUBJECT}/texts/nova-lingua-brasileira`;
const DRAFT = `${SUBJECT}/texts/rascunho`;
// BL-12: questions are only written in the teacher's own draft.
const OWN_DRAFT = `${SUBJECT}/texts/meu-rascunho`;

const text = (status) => ({
  title: 'Nova língua brasileira',
  body: 'Embora várias línguas sejam faladas no Brasil...',
  author: 'Valentina Leite',
  source: 'Ciência Hoje das Crianças',
  year: 2015,
  readingTimeMin: 3,
  order: 1,
  status,
});

// BL-12: what a teacher sends to create a text: a draft, with themselves as the
// author (the lifecycle is tested in texts.test.js).
const newDraft = () => ({
  ...text('draft'),
  createdBy: 'teacher',
  createdByName: 'teacher',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
});

const question = (overrides = {}) => ({
  order: 1,
  statement: 'De acordo com o texto, por que há quem diga que o português do Brasil parece outra língua?',
  options: ['A', 'B', 'C', 'D', 'E'],
  correctOptionIndex: 1,
  explanation: 'Nossa pronúncia é tão distinta...',
  ...overrides,
});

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
  // Existing users and content, written as an admin would (bypassing the rules).
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    for (const [uid, role] of [['student', 'student'], ['pending', 'teacher_pending'], ['teacher', 'teacher']]) {
      await setDoc(doc(admin, 'users', uid), { uid, name: uid, username: uid, email: `${uid}@delta.edu`, role, createdAt: Timestamp.now() });
    }
    await setDoc(doc(admin, SUBJECT), { name: 'Língua Portuguesa', order: 7 });
    await setDoc(doc(admin, PUBLISHED), text('published'));
    await setDoc(doc(admin, `${PUBLISHED}/questions/q1`), question());
    await setDoc(doc(admin, DRAFT), text('draft'));
    await setDoc(doc(admin, `${DRAFT}/questions/q1`), question());
    await setDoc(doc(admin, OWN_DRAFT), { ...text('draft'), createdBy: 'teacher', createdByName: 'teacher' });
  });
});

after(async () => {
  await env.cleanup();
});

describe('reading content: students', () => {
  test('a student can list the subjects', async () => {
    await assertSucceeds(getDocs(collection(db('student'), 'subjects')));
  });

  test('a student can list the published texts of a subject', async () => {
    await assertSucceeds(getDocs(query(collection(db('student'), `${SUBJECT}/texts`), where('status', '==', 'published'))));
  });

  test('a student cannot list texts without asking only for published ones', async () => {
    await assertFails(getDocs(collection(db('student'), `${SUBJECT}/texts`)));
  });

  test('a student can open a published text and its questions', async () => {
    await assertSucceeds(getDoc(doc(db('student'), PUBLISHED)));
    await assertSucceeds(getDocs(collection(db('student'), `${PUBLISHED}/questions`)));
  });

  test('a student cannot open a draft text or its questions', async () => {
    await assertFails(getDoc(doc(db('student'), DRAFT)));
    await assertFails(getDocs(collection(db('student'), `${DRAFT}/questions`)));
  });

  test('a visitor (not logged in) cannot read the subjects', async () => {
    await assertFails(getDocs(collection(db(null), 'subjects')));
  });
});

describe('TC12: only approved teachers write content', () => {
  for (const uid of ['student', 'pending']) {
    test(`a ${uid} cannot create a subject, a text or a question`, async () => {
      await assertFails(setDoc(doc(db(uid), 'subjects/artes'), { name: 'Artes', order: 1 }));
      await assertFails(setDoc(doc(db(uid), `${SUBJECT}/texts/novo`), text('published')));
      await assertFails(setDoc(doc(db(uid), `${PUBLISHED}/questions/q2`), question({ order: 2 })));
    });
  }

  test('an approved teacher can create a text and a question', async () => {
    await assertSucceeds(setDoc(doc(db('teacher'), `${SUBJECT}/texts/novo`), newDraft()));
    await assertSucceeds(setDoc(doc(db('teacher'), `${SUBJECT}/texts/novo/questions/q1`), question()));
  });

  test("BL-12: an approved teacher cannot see someone else's draft", async () => {
    await assertFails(getDoc(doc(db('teacher'), DRAFT)));
    await assertFails(getDocs(collection(db('teacher'), `${SUBJECT}/texts`)));
  });
});

describe('BL-12 TC06: subjects only through the seed', () => {
  // Only the admin creates subjects, with tool/seed_content.mjs (the Admin SDK
  // skips the rules). Teachers choose one of the existing subjects.
  test('an approved teacher cannot create, rename or delete a subject', async () => {
    await assertFails(setDoc(doc(db('teacher'), 'subjects/artes'), { name: 'Artes', order: 1 }));
    await assertFails(updateDoc(doc(db('teacher'), SUBJECT), { name: 'Português' }));
    await assertFails(deleteDoc(doc(db('teacher'), SUBJECT)));
  });
});

describe('TC13: content must follow the TCC rules', () => {
  // In the teacher's own draft, so only the shape of the question is being tested.
  test('a question with 4 alternatives is denied', async () => {
    await assertFails(setDoc(doc(db('teacher'), `${OWN_DRAFT}/questions/q2`), question({ options: ['A', 'B', 'C', 'D'] })));
  });

  test('an alternative that is not text is denied', async () => {
    await assertFails(setDoc(doc(db('teacher'), `${OWN_DRAFT}/questions/q2`), question({ options: ['A', 'B', 'C', 'D', 5] })));
  });

  test('a correct answer outside A–E is denied (-1 only means "not marked yet")', async () => {
    await assertFails(setDoc(doc(db('teacher'), `${OWN_DRAFT}/questions/q2`), question({ correctOptionIndex: 5 })));
    await assertFails(setDoc(doc(db('teacher'), `${OWN_DRAFT}/questions/q2`), question({ correctOptionIndex: -2 })));
  });

  test('a text without an author is denied', async () => {
    const { author, ...withoutAuthor } = newDraft();
    await assertFails(setDoc(doc(db('teacher'), `${SUBJECT}/texts/novo`), withoutAuthor));
  });

  test('a text without a source is denied', async () => {
    const { source, ...withoutSource } = newDraft();
    await assertFails(setDoc(doc(db('teacher'), `${SUBJECT}/texts/novo`), withoutSource));
  });

  test('a text with an unknown status is denied', async () => {
    await assertFails(setDoc(doc(db('teacher'), `${SUBJECT}/texts/novo`), { ...newDraft(), status: 'archived' }));
  });
});
