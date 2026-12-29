// BL-08: writes the reading content from tool/content/ to Firestore.
//
//   node tool/seed_content.mjs --emulator      local emulators (start them first)
//   node tool/seed_content.mjs --production    PRODUCTION (needs admin credentials,
//                                              like tool/migrate_usernames.mjs)
//
// tool/content/subjects.json                   the 8 subjects
// tool/content/{subjectId}/{textId}.json       a text and its questions
//
// Running it again gives the same result: documents are overwritten and
// questions that were removed from a file are deleted.
// "_review" keys are notes for the advisor and are never written.
// BL-20: a published text needs at least 5 questions (each attempt draws 5),
// and no alternative may depend on its position (they are shuffled).
// BL-12: the texts are signed by the DELTA team ('seed'), so no teacher can
// edit them, and every question must be complete (the app hides the others).

import { readdirSync, readFileSync, statSync } from 'node:fs';
import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';

const projectId = 'delta-eae4d'; // must match lib/firebase_options.dart
const emulator = process.argv.includes('--emulator');
const production = process.argv.includes('--production');

if (emulator === production) {
  console.error('Choose where to write: --emulator or --production');
  process.exit(1);
}
if (emulator) {
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
}

const contentDir = new URL('./content/', import.meta.url);
const readJson = (url) => JSON.parse(readFileSync(url, 'utf8'));

// BL-20: alternatives that only make sense in a fixed place, like "Nenhuma
// das anteriores" or "As alternativas A e C", can't be shuffled.
const dependsOnPosition = (option) =>
  /\b(nenhuma|todas)\s+(as|das)\s+(alternativas\s+)?(anteriores|acima)\b/i.test(option) ||
  /\balternativas?\s+[A-E]\b/.test(option);

// 1. Read and check everything before writing anything.
const subjects = readJson(new URL('subjects.json', contentDir));
const texts = [];
const problems = [];

for (const subject of subjects) {
  const dir = new URL(`${subject.id}/`, contentDir);
  let files = [];
  try {
    if (statSync(dir).isDirectory()) files = readdirSync(dir).filter((f) => f.endsWith('.json'));
  } catch {
    // No folder: a subject without texts yet.
  }
  for (const file of files) {
    const id = file.replace(/\.json$/, '');
    const text = readJson(new URL(file, dir));
    const where = `${subject.id}/${file}`;
    for (const field of ['title', 'author', 'source']) {
      if (!text[field]) problems.push(`${where}: missing "${field}"`);
    }
    if (!['draft', 'published'].includes(text.status)) problems.push(`${where}: status must be draft or published`);
    // BL-20: every attempt draws 5 questions, so a published text needs at least 5.
    const count = text.questions?.length ?? 0;
    if (text.status === 'published' && count < 5) problems.push(`${where}: a published text needs at least 5 questions (it has ${count})`);
    (text.questions ?? []).forEach((q, i) => {
      if (!q.statement?.trim()) problems.push(`${where}: question ${i + 1} needs a statement`);
      if (q.options?.length !== 5) problems.push(`${where}: question ${i + 1} must have 5 alternatives`);
      if (q.options?.some((option) => !option?.trim())) problems.push(`${where}: question ${i + 1} has an empty alternative`);
      if (!(q.correctOptionIndex >= 0 && q.correctOptionIndex <= 4)) problems.push(`${where}: question ${i + 1} needs a correct answer from 0 to 4`);
      // BL-20: the alternatives are shuffled, so none may depend on its position.
      const fixed = q.options?.find(dependsOnPosition);
      if (fixed) problems.push(`${where}: question ${i + 1}, "${fixed}" depends on its position, but the alternatives are shuffled`);
    });
    texts.push({ subjectId: subject.id, id, text });
  }
}
if (problems.length) {
  console.error('Nothing was written. Fix the content first:');
  for (const problem of problems) console.error(`  ✗ ${problem}`);
  process.exit(1);
}

// 2. Write.
initializeApp({ projectId });
const db = getFirestore();
console.log(`${emulator ? 'EMULATOR' : 'PRODUCTION'} (${projectId})\n`);

for (const { id, name, order } of subjects) {
  await db.doc(`subjects/${id}`).set({ name, order });
}
console.log(`✓ ${subjects.length} subjects`);

for (const { subjectId, id, text } of texts) {
  const ref = db.doc(`subjects/${subjectId}/texts/${id}`);
  await ref.set({
    title: text.title,
    body: text.paragraphs.join('\n\n'),
    author: text.author,
    source: text.source,
    ...(text.year ? { year: text.year } : {}),
    ...(text.sourceUrl ? { sourceUrl: text.sourceUrl } : {}),
    readingTimeMin: text.readingTimeMin,
    order: text.order,
    status: text.status,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    createdBy: 'seed',
    createdByName: 'Equipe DELTA',
  });

  const batch = db.batch();
  const kept = new Set();
  text.questions.forEach((q, i) => {
    const qid = `q${i + 1}`;
    kept.add(qid);
    batch.set(ref.collection('questions').doc(qid), {
      order: i + 1,
      statement: q.statement,
      options: q.options,
      correctOptionIndex: q.correctOptionIndex,
      ...(q.explanation ? { explanation: q.explanation } : {}),
    });
  });
  // Questions removed from the file are removed from Firestore too.
  for (const old of (await ref.collection('questions').get()).docs) {
    if (!kept.has(old.id)) batch.delete(old.ref);
  }
  await batch.commit();
  console.log(`✓ ${subjectId}/${id}: "${text.title}" (${text.status}) with ${text.questions.length} questions`);
}
