// Security rules tests for the text lifecycle (BL-12, 12a):
// draft → in_review → published. The author writes; another teacher reviews.
// The questions change only with their text, while it's a draft.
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
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const TEXTS = 'subjects/lingua-portuguesa/texts';
const ref = (uid, id) => doc(db(uid), `${TEXTS}/${id}`);

// Every change stamps the server's time.
const now = { updatedAt: serverTimestamp() };

// A complete draft by Ana, a teacher. Bia is another teacher, who reviews it.
const text = (overrides = {}) => ({
  title: 'Nova língua brasileira',
  body: 'Embora várias línguas sejam faladas no Brasil...',
  author: 'Valentina Leite',
  source: 'Ciência Hoje das Crianças',
  readingTimeMin: 3,
  order: 1,
  status: 'draft',
  createdBy: 'ana',
  createdByName: 'Ana',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

// A complete question. In a draft it may still be incomplete.
const question = (overrides = {}) => ({
  order: 1,
  statement: 'Por que há quem diga que o português do Brasil parece outra língua?',
  options: ['A', 'B', 'C', 'D', 'E'],
  correctOptionIndex: 1,
  ...overrides,
});
const qref = (uid, textId, id) => doc(db(uid), `${TEXTS}/${textId}/questions/${id}`);

// "Aprovar e publicar": who approved it, and when.
const approval = (uid, name) => ({
  status: 'published',
  reviewedBy: uid,
  reviewedByName: name,
  reviewedAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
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
  // Existing users and one text in each state, written as an admin would.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    for (const [uid, name, role] of [['ana', 'Ana', 'teacher'], ['bia', 'Bia', 'teacher'],
      ['pending', 'Pedro', 'teacher_pending'], ['student', 'Sara', 'student']]) {
      await setDoc(doc(admin, 'users', uid), {
        uid, name, username: uid, email: `${uid}@delta.edu`, role, createdAt: serverTimestamp(),
      });
    }
    await setDoc(doc(admin, `${TEXTS}/rascunho`), text());
    await setDoc(doc(admin, `${TEXTS}/devolvido`), text({ reviewNote: 'Falta o link da fonte.' }));
    await setDoc(doc(admin, `${TEXTS}/em-revisao`), text({ status: 'in_review' }));
    await setDoc(doc(admin, `${TEXTS}/publicado`), text({ ...approval('bia', 'Bia') }));
    // The TCC text comes from the seed: no teacher is its author.
    await setDoc(doc(admin, `${TEXTS}/tcc`), text({ status: 'published', createdBy: 'seed', createdByName: 'Equipe DELTA' }));
    for (const id of ['rascunho', 'em-revisao', 'publicado', 'tcc']) {
      await setDoc(doc(admin, `${TEXTS}/${id}/questions/q1`), question());
    }
  });
});

after(async () => {
  await env.cleanup();
});

describe('BL-12 TC01: a teacher creates a draft as its author', () => {
  test('a teacher creates a draft with their own uid and name', async () => {
    await assertSucceeds(setDoc(ref('ana', 'novo'), text()));
  });

  test('a draft may be incomplete', async () => {
    await assertSucceeds(setDoc(ref('ana', 'novo'), text({ title: '', body: '', author: '', source: '' })));
  });

  test('nobody creates a text in the name of another teacher', async () => {
    // Bia signed in, but the text says Ana wrote it.
    await assertFails(setDoc(ref('bia', 'novo'), text()));
    await assertFails(setDoc(ref('ana', 'novo'), text({ createdByName: 'Bia' })));
  });

  test('a new text is always a draft, never reviewed', async () => {
    await assertFails(setDoc(ref('ana', 'novo'), text({ status: 'in_review' })));
    await assertFails(setDoc(ref('ana', 'novo'), text({ status: 'published' })));
    await assertFails(setDoc(ref('ana', 'novo'), text({ reviewNote: 'Aprovado.' })));
  });
});

describe('BL-12 TC02: only the author changes a text, and only as a draft', () => {
  test('the author saves their draft', async () => {
    await assertSucceeds(updateDoc(ref('ana', 'rascunho'), { title: 'Novo título', ...now }));
  });

  test('another teacher cannot change the draft', async () => {
    await assertFails(updateDoc(ref('bia', 'rascunho'), { title: 'Novo título', ...now }));
  });

  test('nobody changes a text in review or a published text', async () => {
    await assertFails(updateDoc(ref('ana', 'em-revisao'), { title: 'Novo título', ...now }));
    await assertFails(updateDoc(ref('ana', 'publicado'), { title: 'Novo título', ...now }));
    await assertFails(updateDoc(ref('bia', 'publicado'), { title: 'Novo título', ...now }));
  });

  test('nobody changes the seeded TCC text', async () => {
    await assertFails(updateDoc(ref('ana', 'tcc'), { title: 'Novo título', ...now }));
    await assertFails(updateDoc(ref('bia', 'tcc'), { status: 'draft', ...now }));
  });

  test('the author cannot change who wrote the text', async () => {
    await assertFails(updateDoc(ref('ana', 'rascunho'), { createdByName: 'Outra', ...now }));
  });

  test('the author cannot publish their own draft', async () => {
    await assertFails(updateDoc(ref('ana', 'rascunho'), { status: 'published', ...now }));
  });
});

describe('BL-12 Scenario 1: "Enviar para revisão"', () => {
  test('the author sends a complete draft for review', async () => {
    await assertSucceeds(updateDoc(ref('ana', 'rascunho'), { status: 'in_review', ...now }));
  });

  test('an incomplete draft cannot be sent', async () => {
    await assertFails(updateDoc(ref('ana', 'rascunho'), { status: 'in_review', author: '', ...now }));
  });

  test("the author may clear the reviewer's note, but not write one", async () => {
    await assertSucceeds(updateDoc(ref('ana', 'devolvido'), { status: 'in_review', reviewNote: deleteField(), ...now }));
    await assertFails(updateDoc(ref('ana', 'rascunho'), { reviewNote: 'Aprovado.', ...now }));
  });
});

describe('BL-12 TC03: another teacher reviews', () => {
  test('another teacher approves and publishes it', async () => {
    await assertSucceeds(updateDoc(ref('bia', 'em-revisao'), approval('bia', 'Bia')));
  });

  test('the author cannot approve their own text', async () => {
    await assertFails(updateDoc(ref('ana', 'em-revisao'), approval('ana', 'Ana')));
  });

  test('the approval records who approved it, truthfully', async () => {
    await assertFails(updateDoc(ref('bia', 'em-revisao'), approval('ana', 'Ana')));
    await assertFails(updateDoc(ref('bia', 'em-revisao'), { status: 'published', ...now }));
  });

  test('the reviewer cannot change the text while approving it', async () => {
    await assertFails(updateDoc(ref('bia', 'em-revisao'), { ...approval('bia', 'Bia'), title: 'Outro título' }));
  });

  test('a pending teacher cannot review', async () => {
    await assertFails(updateDoc(ref('pending', 'em-revisao'), approval('pending', 'Pedro')));
  });

  test('another teacher asks for changes with a note', async () => {
    await assertSucceeds(updateDoc(ref('bia', 'em-revisao'), { status: 'draft', reviewNote: 'Falta o link da fonte.', ...now }));
  });

  test('asking for changes needs a note', async () => {
    await assertFails(updateDoc(ref('bia', 'em-revisao'), { status: 'draft', ...now }));
    await assertFails(updateDoc(ref('bia', 'em-revisao'), { status: 'draft', reviewNote: '', ...now }));
  });
});

describe('BL-12 "Tirar do ar"', () => {
  test('the author takes their published text back to draft', async () => {
    await assertSucceeds(updateDoc(ref('ana', 'publicado'), { status: 'draft', ...now }));
  });

  test('another teacher cannot', async () => {
    await assertFails(updateDoc(ref('bia', 'publicado'), { status: 'draft', ...now }));
  });
});

describe('BL-12 "Excluir": only the author deletes, and only a draft', () => {
  test('the author deletes their draft', async () => {
    await assertSucceeds(deleteDoc(ref('ana', 'rascunho')));
  });

  test('another teacher cannot delete it', async () => {
    await assertFails(deleteDoc(ref('bia', 'rascunho')));
  });

  test('nobody deletes a text in review or a published text', async () => {
    await assertFails(deleteDoc(ref('ana', 'em-revisao')));
    await assertFails(deleteDoc(ref('ana', 'publicado')));
  });
});

describe('BL-12 TC04 / TC07: who reads what', () => {
  test('the author reads their draft', async () => {
    await assertSucceeds(getDoc(ref('ana', 'rascunho')));
  });

  test('other teachers cannot read a draft', async () => {
    await assertFails(getDoc(ref('bia', 'rascunho')));
  });

  test('teachers read texts in review', async () => {
    await assertSucceeds(getDoc(ref('bia', 'em-revisao')));
  });

  test('"Meus textos": a teacher lists their own texts', async () => {
    await assertSucceeds(getDocs(query(collection(db('ana'), TEXTS), where('createdBy', '==', 'ana'))));
  });

  test('"Para revisar": a teacher lists the texts in review', async () => {
    await assertSucceeds(getDocs(query(collection(db('bia'), TEXTS), where('status', '==', 'in_review'))));
  });

  test("a teacher cannot list every text, other teachers' drafts included", async () => {
    await assertFails(getDocs(collection(db('bia'), TEXTS)));
  });

  test('students and pending teachers only see published texts', async () => {
    for (const uid of ['student', 'pending']) {
      await assertFails(getDoc(ref(uid, 'rascunho')));
      await assertFails(getDoc(ref(uid, 'em-revisao')));
      await assertSucceeds(getDoc(ref(uid, 'publicado')));
    }
  });

  test('students and pending teachers cannot create texts', async () => {
    await assertFails(setDoc(ref('student', 'novo'), text({ createdBy: 'student', createdByName: 'Sara' })));
    await assertFails(setDoc(ref('pending', 'novo'), text({ createdBy: 'pending', createdByName: 'Pedro' })));
  });
});

describe('BL-12 TC02: questions change only with their draft, by its author', () => {
  test('the author writes and deletes questions in their draft', async () => {
    await assertSucceeds(setDoc(qref('ana', 'rascunho', 'q2'), question({ order: 2 })));
    await assertSucceeds(updateDoc(qref('ana', 'rascunho', 'q1'), { statement: 'Nova pergunta?' }));
    await assertSucceeds(deleteDoc(qref('ana', 'rascunho', 'q1')));
  });

  test('a question in a draft may be incomplete', async () => {
    // -1: no alternative is marked as the correct one yet.
    await assertSucceeds(setDoc(qref('ana', 'rascunho', 'q2'),
      question({ statement: '', options: ['', '', '', '', ''], correctOptionIndex: -1 })));
  });

  test("another teacher cannot write or delete the draft's questions", async () => {
    await assertFails(setDoc(qref('bia', 'rascunho', 'q2'), question()));
    await assertFails(deleteDoc(qref('bia', 'rascunho', 'q1')));
  });

  test('nobody changes the questions of a text in review or published', async () => {
    await assertFails(setDoc(qref('ana', 'em-revisao', 'q2'), question()));
    await assertFails(updateDoc(qref('ana', 'publicado', 'q1'), { statement: 'Outra pergunta?' }));
    await assertFails(deleteDoc(qref('ana', 'publicado', 'q1')));
    await assertFails(updateDoc(qref('bia', 'tcc', 'q1'), { statement: 'Outra pergunta?' }));
  });

  test('students and pending teachers cannot write questions', async () => {
    await assertFails(setDoc(qref('student', 'rascunho', 'q2'), question()));
    await assertFails(setDoc(qref('pending', 'rascunho', 'q2'), question()));
  });
});

describe('BL-12: the editor saves a text and its questions in one batch', () => {
  // One Firestore instance per batch: refs from another instance can't be mixed in.
  const batchFor = (uid) => {
    const firestore = db(uid);
    return { firestore, batch: writeBatch(firestore) };
  };
  const at = (firestore, path) => doc(firestore, `${TEXTS}/${path}`);

  test('a new text and its 5 questions', async () => {
    const { firestore, batch } = batchFor('ana');
    batch.set(at(firestore, 'novo'), text());
    for (let i = 1; i <= 5; i++) batch.set(at(firestore, `novo/questions/q${i}`), question({ order: i }));
    await assertSucceeds(batch.commit());
  });

  test('a draft with 10 questions', async () => {
    // The rules may read at most 20 documents per batch: each question reads
    // only its text, so a draft with many questions still fits.
    const { firestore, batch } = batchFor('ana');
    batch.update(at(firestore, 'rascunho'), { title: 'Novo título', ...now });
    for (let i = 1; i <= 10; i++) batch.set(at(firestore, `rascunho/questions/q${i}`), question({ order: i }));
    await assertSucceeds(batch.commit());
  });

  test('deleting a draft with its questions', async () => {
    const { firestore, batch } = batchFor('ana');
    batch.delete(at(firestore, 'rascunho/questions/q1'));
    batch.delete(at(firestore, 'rascunho'));
    await assertSucceeds(batch.commit());
  });

  test('"Tirar do ar" and changing a question together', async () => {
    // The question rule looks at the text after the batch: a draft again.
    const { firestore, batch } = batchFor('ana');
    batch.update(at(firestore, 'publicado'), { status: 'draft', ...now });
    batch.update(at(firestore, 'publicado/questions/q1'), { statement: 'Nova pergunta?' });
    await assertSucceeds(batch.commit());
  });
});

describe('BL-12 TC04 / TC07: who reads the questions', () => {
  const questions = (uid, textId) => getDocs(collection(db(uid), `${TEXTS}/${textId}/questions`));

  test('the author reads the questions of their draft', async () => {
    await assertSucceeds(questions('ana', 'rascunho'));
  });

  test("other teachers don't read a draft's questions, but read those of a text in review", async () => {
    await assertFails(questions('bia', 'rascunho'));
    await assertSucceeds(questions('bia', 'em-revisao'));
  });

  test('students and pending teachers only read questions of published texts', async () => {
    for (const uid of ['student', 'pending']) {
      await assertFails(questions(uid, 'rascunho'));
      await assertFails(questions(uid, 'em-revisao'));
      await assertSucceeds(questions(uid, 'publicado'));
    }
  });
});
