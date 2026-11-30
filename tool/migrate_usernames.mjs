// BL-02 migration: reserves usernames/{username} for users who signed up before it existed.
//
//   node tool/migrate_usernames.mjs              audit only: reads and reports, never writes
//   node tool/migrate_usernames.mjs --apply      also creates the missing usernames/{username}
//   add --emulator to run against the local emulators instead of production
//
// Production needs admin credentials (Application Default Credentials):
// `gcloud auth application-default login`, or GOOGLE_APPLICATION_CREDENTIALS
// pointing to a service account key kept OUTSIDE this repository.
//
// Conflicts (two profiles with the same username, names that aren't lowercase)
// are only reported: a person decides who keeps the name.

import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

const projectId = 'delta-eae4d'; // must match lib/firebase_options.dart
const apply = process.argv.includes('--apply');
const emulator = process.argv.includes('--emulator');

if (emulator) {
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
  process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
}

initializeApp({ projectId });
const db = getFirestore();
const auth = getAuth();

console.log(`${emulator ? 'EMULATOR' : 'PRODUCTION'} (${projectId}) · ${apply ? 'APPLY' : 'audit only (no writes)'}\n`);

// 1. Who holds which username today (profiles are grouped by the lowercase name).
const users = await db.collection('users').get();
const byUsername = new Map(); // name -> [uid, ...]
const notLowercase = [];
let withoutUsername = 0;

for (const doc of users.docs) {
  const raw = doc.get('username');
  if (typeof raw !== 'string' || !raw.trim()) {
    withoutUsername++;
    continue;
  }
  const name = raw.trim().toLowerCase();
  if (name !== raw) notLowercase.push(raw);
  byUsername.set(name, [...(byUsername.get(name) ?? []), doc.id]);
}

// 2. What's already reserved, and what still needs a reservation.
const reserved = new Map((await db.collection('usernames').get()).docs.map((d) => [d.id, d.get('uid')]));
const toReserve = [];
const conflicts = notLowercase.map((raw) => `${raw}: username not in lowercase`);

for (const [name, uids] of byUsername) {
  if (uids.length > 1) conflicts.push(`${name}: used by ${uids.length} profiles`);
  else if (name.includes('/')) conflicts.push(`${name}: "/" can't be part of a document ID`);
  else if (!reserved.has(name)) toReserve.push([name, uids[0]]);
  else if (reserved.get(name) !== uids[0]) conflicts.push(`${name}: reserved for a different uid`);
}
// Names with a conflict are never reserved automatically.
const conflicted = new Set(notLowercase.map((raw) => raw.trim().toLowerCase()));
const safeToReserve = toReserve.filter(([name]) => !conflicted.has(name));

console.log(`users: ${users.size} profiles`);
console.log(`  already reserved in usernames/: ${[...byUsername.keys()].filter((n) => reserved.has(n)).length}`);
console.log(`  to reserve:                     ${safeToReserve.length}`);
console.log(`  without a username:             ${withoutUsername}`);
if (conflicts.length) {
  console.log('  ⚠️ conflicts (fix by hand, never automatic):');
  for (const conflict of conflicts) console.log(`     ${conflict}`);
}

// 3. Teachers, for the BL-19 audit (adults, so they're listed by name).
const teachers = users.docs.filter((d) => d.get('role') === 'teacher');
console.log(`\nteachers (role: teacher), for the BL-19 audit: ${teachers.length}`);
for (const t of teachers) console.log(`  ${t.get('name')} <${t.get('email')}>`);

// 4. Legacy usuarios (TCC 2019): only counted. Students are never listed by name.
const legacy = await db.collection('usuarios').get();
let withAccount = 0;
let withProfile = 0;
for (const doc of legacy.docs) {
  const email = doc.get('email');
  const account = typeof email === 'string' ? await auth.getUserByEmail(email).catch(() => null) : null;
  if (!account) continue;
  withAccount++;
  if ((await db.doc(`users/${account.uid}`).get()).exists) withProfile++;
}
console.log(`\nlegacy usuarios: ${legacy.size} documents`);
console.log(`  with a Firebase Auth account:    ${withAccount}`);
console.log(`  of those, with a users/ profile: ${withProfile}`);
if (withAccount > withProfile) {
  console.log(`  ⚠️ ${withAccount - withProfile} would be stuck on "Preparando sua conta…" after logging in`);
}

// 5. Apply: create() fails if the document already exists, so a re-run never overwrites.
if (apply && safeToReserve.length) {
  for (let i = 0; i < safeToReserve.length; i += 500) {
    const batch = db.batch(); // a batch holds at most 500 writes
    for (const [name, uid] of safeToReserve.slice(i, i + 500)) {
      batch.create(db.doc(`usernames/${name}`), { uid });
    }
    await batch.commit();
  }
  console.log(`\n✓ reserved ${safeToReserve.length} usernames`);
} else if (!apply) {
  console.log('\nNothing was written. Run again with --apply to create the reservations.');
}
