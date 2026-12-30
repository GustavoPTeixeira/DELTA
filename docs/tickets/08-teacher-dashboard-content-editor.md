# BL-12 — Teacher profile: write, review and evaluate texts

| Field | Value |
|---|---|
| **ID** | BL-12 |
| **Type** | Story |
| **Priority** | High (Phase 3, next after BL-20a) |
| **Story points** | 13 (split into 6 PRs, 12a–12f) |
| **Phase** | 3 |
| **Depends on** | BL-19 (teacher role) ✅, BL-08 (content model) ✅, BL-09 (attempts) ✅, BL-20a (question bank) |
| **Branches** | one per PR: `BL-12-text-lifecycle-rules`, `BL-12-text-editor`, `BL-12-review`, `BL-12-ratings`, `BL-12-reports`, `BL-12-text-stats` |
| **Commit / PR** | `feat(BL-12): <description>` |
| **Was (Jira)** | DEL-11 (absorbs DEL-5, DEL-7, DEL-8) |
| **References** | 2019 TCC, section 7 (future work) · [DELTA Screen Board](https://claude.ai/artifact/Wp9mzLhgPh8inAj36J4DiN) (Novo texto) · [DELTA Build Spec](https://claude.ai/artifact/H8W2ACfFF4hDGyNkebxwma) (PublishChecklist) |

## 📖 Context and Business Rules
Redesigned on 2026-12-18. **There are no classes** (BL-11 dropped): a published text is open to every student, who chooses what to read. The TCC plans "a registration for teachers who want to add new texts from different areas of knowledge and new quizzes". The teacher's job is to:
1. **Write texts**, each with a bank of 5 or more questions (BL-20).
2. **Evaluate the texts** in the system, in 4 ways: **review before publishing**, **ratings and comments**, **reports** of false or inappropriate content, and **anonymous statistics** per text.

This replaces the class-based dashboard of the original ticket (see the git history before 2026-12-18).

**Decisions (2026-12-18):**
- **Teachers only see anonymous statistics.** Without classes, reading individual minors' results is hard to justify (LGPD). Teachers lose the access they have today to students' profiles and attempts.
- **Only the admin creates subjects**, through the seed. Teachers choose one of the existing subjects.
- **Nothing reaches students without a second teacher's review.** The author never approves their own text.
- **A report takes the text away from students at once.** Students are minors, so a text reported as false stays hidden until another teacher looks at it. Only approved teachers can report, and their name is recorded.

### Text lifecycle: `draft` → `in_review` → `published`

| Action (pt-BR label) | Who | From → to | Notes |
|---|---|---|---|
| "Salvar rascunho" | the author | new or `draft` → `draft` | anything may be incomplete |
| "Enviar para revisão" | the author | `draft` → `in_review` | only with the checklist complete; clears `reviewNote` |
| "Aprovar e publicar" | another teacher | `in_review` → `published` | records `reviewedBy`, `reviewedAt` |
| "Pedir mudanças" | another teacher | `in_review` → `draft` | a note for the author is required |
| "Tirar do ar" | the author | `published` → `draft` | the only way to change a published text |
| "Denunciar" | another teacher | `published` → `in_review` | sets `reported`; see Reports |
| "Manter publicado" | a teacher who is neither the author nor a reporter | reported `in_review` → `published` | clears `reported` |
| "Devolver ao autor" | a teacher who is neither the author nor a reporter | reported `in_review` → `draft` | clears `reported`; a note is required |
| "Excluir" | the author | `draft` → deleted | its questions too |

The text and its questions can only change while the text is a `draft`. In review and once published they're locked, for everyone.

### Who sees what

| | Students | The author | Other teachers |
|---|---|---|---|
| `draft` texts and their questions | — | ✓ | — |
| `in_review` texts and their questions | — | ✓ | ✓ |
| `published` texts and their questions | ✓ | ✓ | ✓ |
| Ratings, reports and statistics of a text | — | ✓ | ✓ |
| Students' profiles and attempts | only their own | — | — |

Teachers don't read each other's profiles either. The author's, reviewer's and reporter's names are copied into the documents they write.

### Data

New fields on `subjects/{subjectId}/texts/{textId}`:

| Field | Meaning |
|---|---|
| `status` | `draft`, `in_review` or `published` (today: `draft` or `published`) |
| `createdBy`, `createdByName` | the author's uid and name; `'seed'` and "Equipe DELTA" for seeded texts |
| `updatedAt` | server time of the last change |
| `reviewedBy`, `reviewedByName`, `reviewedAt` | the last approval |
| `reviewNote` | the last "Pedir mudanças" or "Devolver ao autor" note, shown to the author |
| `reported` | `true` while a report keeps the text in review |

The questions keep their fields (BL-08, BL-20). While their text is a draft they may be incomplete: empty texts, and `correctOptionIndex` -1 while no answer is marked. The students' app only shows complete questions.

New subcollections of a text:

| Path | Written by | Fields |
|---|---|---|
| `ratings/{teacherUid}` | that teacher, not the author, while the text is published; can be changed | `stars` (1–5), `comment` (optional, up to 1000), `teacherName`, `updatedAt` |
| `reports/{teacherUid}` | that teacher, not the author, once per text | `reason` (`false_information` or `inappropriate`), `details` (10–1000), `teacherName`, `createdAt` |
| `stats/summary` | students, in the same batch as their attempt | `attempts`, `correct` (sum of right answers), `shown.{questionId}`, `missed.{questionId}`, `lastAttemptId`, `updatedAt` |

**Statistics stay anonymous:** the summary holds only totals. The rules check every change against the attempt saved in the same batch (`lastAttemptId` under the student's own `users/{uid}/attempts`): +1 attempt, `correct` equal to the attempt's, +1 `shown` for each of its 5 questions, and +0 or +1 `missed` for each. No uid or name is stored.

**Scope, by PR:**

| PR | Scope |
|---|---|
| **12a** | Data and rules: the lifecycle and the new fields, `TextModel` and the seed (`createdByName`). Rules: texts and questions written only by their author and only as drafts; review transitions; teachers lose `get`/`list` on students' profiles and `read` on attempts; subjects only through the seed. Rules tests, then the rules deploy. |
| **12b** | "Meus textos" (the teacher's texts in every status, across subjects) and the editor: Matéria (one of the existing subjects), Título, Autor, Fonte, Ano and Link (optional), Texto, and 5 or more questions, each with a statement, 5 alternatives, the correct one and an optional explanation. `PublishChecklist`: Matéria e título · Autor e fonte · Texto · N de 5 questões completas · nenhuma alternativa depende da posição (the seed's BL-20 check). "Salvar rascunho" always works; "Enviar para revisão" unlocks with the checklist complete. "Tirar do ar" and "Excluir". |
| **12c** | "Para revisar": other teachers' texts in review. The text as students see it, plus the questions with the correct answers and explanations. "Aprovar e publicar" and "Pedir mudanças" (note required). The author sees the note on the draft. |
| **12d** | "Biblioteca" (every published text) and ratings: stars and an optional comment, changed at any time; the average and every comment, with names. Hidden on the teacher's own texts. |
| **12e** | Reports: "Denunciar" in the Biblioteca, with the reason and details; the confirmation says the text leaves the students at once. Reported texts appear in "Para revisar" with the reports; "Manter publicado" or "Devolver ao autor". |
| **12f** | Anonymous statistics: the student's batch (attempt + summary), the rules, and the screen: attempts, average out of 5 and the share of wrong answers per question. They only appear from 5 attempts on ("As estatísticas aparecem a partir de 5 tentativas."). An admin script fills the summaries from the attempts saved before 12f. |

The teacher area gets 3 tabs: **Meus textos**, **Para revisar** and **Biblioteca**. Perfil stays on the app bar icon. Plain Material until BL-07, which adds the final navigation.

**Implementation notes:**
- "Meus textos" and "Para revisar" list texts across subjects, so they use collection group queries on `texts` (`createdBy == uid`, `status == 'in_review'`). They need a `match /{path=**}/texts/{textId}` read rule and maybe composite indexes in `firestore.indexes.json`.
- A new text gets the next `order` in its subject, and `readingTimeMin` comes from its word count.
- The editor writes the text and all its questions in one batch, including deleting the questions that were removed.
- No Riverpod (working agreement): a `TeacherServices` bundle, like `StudentServices`, passed in by `AuthGate`.
- From 12a, for the editor: `createdAt`, `updatedAt` and `reviewedAt` are written with `FieldValue.serverTimestamp()` (the rules require the server's time), and `createdByName`/`reviewedByName` are copied from the teacher's own profile. Question writes look at the text after the batch (`getAfter`), so a new text and its questions go in one batch. The editor reads the questions itself: `ContentRepository.getQuestions` leaves out incomplete ones.

---

### 🎯 User Stories & Acceptance Criteria (BDD)

#### Scenario 1: A teacher writes a text and sends it for review
- **Given** I am a teacher writing a new text
- **When** I fill in subject, title, author and source, the text and 6 complete questions, and tap "Enviar para revisão"
- **Then** the text shows "Em revisão" in Meus textos
- **And** students don't see it yet

#### Scenario 2: Sending is blocked while something is missing
- **Given** my draft has only 4 questions, or no author and source, or an alternative like "Nenhuma das anteriores"
- **Then** "Enviar para revisão" is disabled and the checklist shows what is missing
- **And** "Salvar rascunho" still works

#### Scenario 3: Another teacher approves the text
- **Given** a text from another teacher is in review
- **When** I read it and tap "Aprovar e publicar"
- **Then** students see it in its subject, and the quiz draws 5 of its questions

#### Scenario 4: The reviewer asks for changes
- **Given** a text from another teacher is in review
- **When** I tap "Pedir mudanças" and write what to fix
- **Then** the text goes back to its author as a draft, with my note

#### Scenario 5: Nobody approves their own text
- **Given** my own text is in review
- **Then** it doesn't appear in my "Para revisar"
- **And** approving it through the SDK is denied

#### Scenario 6: A teacher reports false information
- **Given** a published text from another teacher
- **When** I tap "Denunciar", choose "Informação falsa" and explain why
- **Then** students stop seeing the text at once
- **And** it appears in "Para revisar" as reported, for a teacher who is neither the author nor me
- **When** that teacher taps "Manter publicado"
- **Then** students see it again

#### Scenario 7: Ratings and comments
- **Given** a published text from another teacher
- **When** I give it 4 stars and a comment
- **Then** the author and the other teachers see the average and my comment with my name
- **And** students see neither

#### Scenario 8: Anonymous statistics
- **Given** 6 students answered a text's quiz
- **When** a teacher opens the text
- **Then** they see 6 attempts, the average out of 5 and the share of wrong answers per question
- **And** no student's name or result appears anywhere

#### Scenario 9: Teachers can't read students' data
- **Given** I am a teacher
- **When** I try to read a student's profile or attempts through the SDK
- **Then** it is denied

#### Scenario 10: Students can't reach the teacher area
- **Given** I am a student
- **When** I try to write a text, read a draft, rate or report a text through the SDK
- **Then** it is denied

---

### 🧪 Test Case Matrix (QA Guide)

| ID | PR | Scenario | Type | Expected Result |
|---|---|---|---|---|
| **TC01** | 12a | Teacher creates a draft as its author; with another `createdBy` | Security | Allowed; denied |
| **TC02** | 12a | Teacher edits another teacher's draft, or any text in review or published | Security | Denied (text and questions) |
| **TC03** | 12a | Author approves their own text; another teacher approves it | Security | Denied; allowed |
| **TC04** | 12a | Other teachers read a draft; a text in review | Security | Denied; allowed |
| **TC05** | 12a | Teacher reads a student's profile (`get`, `list`) or attempts | Security | Denied |
| **TC06** | 12a | Teacher writes a subject | Security | Denied |
| **TC07** | 12a | Student writes a text, reads a draft or a text in review | Security | Denied |
| **TC08** | 12b | Editor checklist | Widget | Each item turns ✓; "Enviar para revisão" unlocks only with all of them |
| **TC09** | 12b | Saving an incomplete draft | Widget | Saved; invisible to students and other teachers |
| **TC10** | 12b | Alternative "Nenhuma das anteriores" | Unit | The checklist item fails |
| **TC11** | 12b | "Tirar do ar" on a published text | Widget | Back to draft; students stop seeing it |
| **TC12** | 12c | Approving a text with 7 questions | Widget | Published; students' quizzes draw 5 of the 7 |
| **TC13** | 12c | "Pedir mudanças" with an empty note; with a note | Widget | Button disabled; draft with the note shown to the author |
| **TC14** | 12d | Rating, then changing the rating | Widget | The average follows the latest rating |
| **TC15** | 12d | Rating one's own text, or a text that isn't published | Security | Denied |
| **TC16** | 12e | Reporting a published text | Widget + Security | In review at once, `reported`; students can't read it |
| **TC17** | 12e | The reporter or the author resolves the report; a third teacher does | Security | Denied; allowed |
| **TC18** | 12e | The same teacher reports the same text twice | Security | Denied |
| **TC19** | 12f | Finishing a quiz | Widget | The summary gets +1 attempt, the right answers, and +1 shown per question |
| **TC20** | 12f | A summary change that doesn't match the attempt in the batch | Security | Denied |
| **TC21** | 12f | A text with 4 attempts | Widget | "As estatísticas aparecem a partir de 5 tentativas." |
| **TC22** | 12f | Admin script on existing attempts | Tooling | The summaries match the attempts |

---

### 📸 Evidence Requested from QA
- [ ] Screenshots of the 3 tabs, the editor with the checklist, and a text's ratings and statistics
- [ ] Video: a teacher writes a text, another approves it, a student reads it and answers the quiz
- [ ] Video: a teacher reports a text, it disappears for the student, a third teacher keeps it published
- [ ] Output of the rules test suite
- [ ] Confirmation of the test environment (Android/Emulator/Windows/Web)

---

### ⚠️ Known limits
- **The rules can't count a text's questions or check that each one is complete.** "5 or more complete questions" is checked by the editor's checklist, by the reviewer and by the seed. If an incomplete question is published anyway, the students' app leaves it out, so that quiz may have fewer than 5.
- **The statistics can be forged** by a student who programs, like the points (BL-09). A Cloud Function (Blaze plan) would remove that.
- **The 5-attempt threshold is only in the app.** The summary holds no uid or name either way.
- **Names are copied when written.** A teacher who renames their profile keeps the old name on earlier texts, ratings and reports.
- **Review needs 2 approved teachers.** With only one, only the admin can publish, through the seed.
- **One report per teacher per text**, even after the text is fixed and published again.
- **A save with many questions may need more than one batch.** Each question written or deleted reads its text once, and the rules read at most 20 documents per batch. The emulator doesn't enforce this limit, so 12b checks the editor's save against the real project.
- **Taking a text off the air also takes it from the students' history.** Their attempts stay in Meu progresso and still count for points, but the review and "Continue lendo" can't open the text until it's published again.

### 🔨 Status: in progress, 6 PRs (validated 2026-12-18)
Validated with the user on 2026-12-18: the lifecycle (Scenarios 1–5), the report taking the text away at once (Scenario 6), the 6-PR split and the estimate.

| PR | Status |
|---|---|
| **12a** Data and rules | 🧪 in review: TC01 ✅ TC02 ✅ TC03 ✅ TC04 ✅ TC05 ✅ TC06 ✅ TC07 ✅ (rules tests); rules deploy and content seed after the merge |
| 12b Meus textos and the editor | ⬜ |
| 12c Para revisar | ⬜ |
| 12d Biblioteca and ratings | ⬜ |
| 12e Reports | ⬜ |
| 12f Anonymous statistics | ⬜ |
