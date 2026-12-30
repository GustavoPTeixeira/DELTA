// Security rules tests for quiz attempts and the weekly goal (BL-09):
// users/{uid}/attempts/{attemptId} and users/{uid}.weeklyGoal.
// Since BL-20 an attempt also stores the drawn questions and the order of
// the alternatives shown. Since BL-12 only the student reads their attempts;
// teachers see anonymous statistics per text instead (12f).
// Run from the project root: npm --prefix firestore_tests test

import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  addDoc,
  collection,
  collectionGroup,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';

let env;

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

// A finished quiz: 4 of 5 right, so 40 points, at the server's time.
// BL-20: 5 questions drawn from the bank, in the order shown, and the order
// of the alternatives shown for each one ("20413": A showed the original 2).
const attempt = (overrides = {}) => ({
  subjectId: 'lingua-portuguesa',
  textId: 'nova-lingua-brasileira',
  textTitle: 'Nova língua brasileira',
  correct: 4,
  total: 5,
  answers: [1, 3, 0, 2, 0],
  questionIds: ['q7', 'q2', 'q5', 'q1', 'q8'],
  optionOrders: ['20413', '01234', '43210', '12340', '30142'],
  pointsEarned: 40,
  finishedAt: serverTimestamp(),
  ...overrides,
});

const attempts = (uid, as = uid) => collection(db(as), 'users', uid, 'attempts');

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
  // Existing users and one attempt by 'ana', written as an admin would.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    for (const [uid, role] of [['ana', 'student'], ['bia', 'student'], ['pending', 'teacher_pending'], ['teacher', 'teacher']]) {
      await setDoc(doc(admin, 'users', uid), {
        uid, name: uid, username: uid, email: `${uid}@delta.edu`, role, createdAt: Timestamp.now(),
      });
    }
    await setDoc(doc(admin, 'users/ana/attempts/a1'), { ...attempt(), finishedAt: Timestamp.now() });
  });
});

after(async () => {
  await env.cleanup();
});

describe('saving an attempt', () => {
  test('a student saves their own valid attempt', async () => {
    await assertSucceeds(addDoc(attempts('ana'), attempt()));
  });

  test("a student cannot save an attempt in someone else's history", async () => {
    await assertFails(addDoc(attempts('ana', 'bia'), attempt()));
  });

  test('a visitor (not logged in) cannot save an attempt', async () => {
    await assertFails(addDoc(collection(db(null), 'users', 'ana', 'attempts'), attempt()));
  });
});

describe('the attempt must be coherent', () => {
  test('points that do not match the right answers are denied (no "+1000 pontos")', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ pointsEarned: 1000 })));
  });

  test('more right answers than questions are denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ correct: 6, pointsEarned: 60 })));
  });

  test('a number of answers different from the questions is denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ answers: [1, 3, 0, 2] })));
  });

  test('a made-up date is denied (it would fake the streak)', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ finishedAt: Timestamp.fromDate(new Date('2026-01-01')) })));
  });

  test('an extra field is denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ grade: 10 })));
  });
});

describe('BL-20 TC08: the drawn questions match the answers', () => {
  test('a number of drawn questions different from the total is denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ questionIds: ['q7', 'q2', 'q5', 'q1'] })));
  });

  test('a number of alternative orders different from the total is denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ optionOrders: ['20413', '01234', '43210', '12340', '30142', '01234'] })));
  });

  test('drawn questions that are not a list are denied', async () => {
    await assertFails(addDoc(attempts('ana'), attempt({ questionIds: 'q7,q2,q5,q1,q8' })));
  });

  test('an attempt without the drawn questions (an app from before BL-20) is denied', async () => {
    const { questionIds, optionOrders, ...before } = attempt();
    await assertFails(addDoc(attempts('ana'), before));
  });
});

describe('TC08: who reads the history', () => {
  test('a student reads their own attempts', async () => {
    await assertSucceeds(getDocs(attempts('ana')));
  });

  test("a student cannot read another student's attempts", async () => {
    await assertFails(getDocs(attempts('ana', 'bia')));
    await assertFails(getDoc(doc(db('bia'), 'users/ana/attempts/a1')));
  });

  test('BL-12 TC05: an approved teacher cannot read them either', async () => {
    await assertFails(getDocs(attempts('ana', 'teacher')));
    await assertFails(getDoc(doc(db('teacher'), 'users/ana/attempts/a1')));
    // Nor everyone's attempts at once, the query a dashboard would need.
    await assertFails(getDocs(collectionGroup(db('teacher'), 'attempts')));
  });

  test('a pending teacher cannot', async () => {
    await assertFails(getDocs(attempts('ana', 'pending')));
  });
});

describe('TC09: the history cannot be changed', () => {
  test('a student cannot edit their own attempt', async () => {
    await assertFails(updateDoc(doc(db('ana'), 'users/ana/attempts/a1'), { correct: 5, pointsEarned: 50 }));
  });

  test('a student cannot delete their own attempt', async () => {
    await assertFails(deleteDoc(doc(db('ana'), 'users/ana/attempts/a1')));
  });
});

describe('TC05: weekly goal from 1 to 7', () => {
  test('a student sets a goal of 3', async () => {
    await assertSucceeds(updateDoc(doc(db('ana'), 'users/ana'), { weeklyGoal: 3 }));
  });

  for (const goal of [0, 8]) {
    test(`a goal of ${goal} is denied`, async () => {
      await assertFails(updateDoc(doc(db('ana'), 'users/ana'), { weeklyGoal: goal }));
    });
  }

  test('a goal that is not a whole number is denied', async () => {
    await assertFails(updateDoc(doc(db('ana'), 'users/ana'), { weeklyGoal: '3' }));
  });

  test('the goal cannot be used to sneak in a role change', async () => {
    await assertFails(updateDoc(doc(db('ana'), 'users/ana'), { weeklyGoal: 3, role: 'teacher' }));
  });

  test("a student cannot change another student's goal", async () => {
    await assertFails(updateDoc(doc(db('bia'), 'users/ana'), { weeklyGoal: 3 }));
  });
});
