# BL-20 — Question bank: 5 random questions per attempt, shuffled alternatives

| Field | Value |
|---|---|
| **ID** | BL-20 |
| **Type** | Story |
| **Priority** | High (before BL-12 and before the pilot) |
| **Story points** | 5 |
| **Phase** | 2 |
| **Depends on** | BL-09 (attempts) |
| **Branch** | `BL-20-question-bank` |
| **Commit / PR** | `feat(BL-20): <description>` |

## 📖 Context and Business Rules
Decided on 2026-12-18, together with the new teacher profile: each text has a **bank of 5 or more questions**, and each student gets **5 of them, drawn at random**. Two students side by side don't answer the same quiz, and "Refazer" brings different questions. A quiz still has 5 questions (RF5).

**Rules:**
- A text can only be published with **at least 5 questions** (checked by the editor in BL-12; the seed checks it too).
- **A new draw on every attempt**, "Refazer" included.
- **The order of the alternatives (A–E) is shuffled** for each question in each attempt, so neighbors can't copy letters. The correct answer follows its alternative.
- The feedback and the review use **the letters the student saw** ("Quase! A resposta certa é a B.").
- The attempt stores **which questions were drawn** (`questionIds`, in the order shown) and enough to show the same alternative order in the review. Firestore doesn't allow lists inside lists, so the order is stored per question as a short string (e.g. `"20413"`) or a flat list; to be decided when building.
- A text with exactly 5 questions shows all 5, in random order.
- Points and the grade don't change: 10 per right answer, grade from 0 to 10.

**Scope:**
1. `QuizSession` draws 5 questions and shuffles the alternatives, with an injectable `Random` so tests can use a fixed seed.
2. `AttemptModel` + rules: `questionIds` (exactly `total` ids) and the shown alternative order.
3. The Progresso review (9c) rebuilds the attempt from `questionIds` and the stored order, not from the text's current questions.
4. `tool/seed_content.mjs` accepts more than 5 questions per text and refuses fewer than 5.
5. Content: more questions for "Nova língua brasileira", written with the advisor (today it has exactly 5).

---

### 🎯 Acceptance Criteria (BDD)

#### Scenario 1: Different quizzes for different students
- **Given** a text with 8 questions
- **When** two students open its quiz
- **Then** each gets 5 questions, drawn at random

#### Scenario 2: "Refazer" draws again
- **Given** I finished the quiz
- **When** I tap "Refazer"
- **Then** a new draw of 5 questions starts

#### Scenario 3: Shuffled alternatives, correct feedback
- **Given** the alternatives of a question were shuffled
- **When** I answer it wrong
- **Then** "Quase! A resposta certa é a X." names the letter I saw for the right alternative

#### Scenario 4: Reviewing a past attempt
- **Given** a finished attempt
- **When** I open it from Meu progresso
- **Then** I see the same questions, with the alternatives in the same order as when I answered

---

### 🧪 Test Case Matrix

| ID | Scenario | Type | Expected Result |
|---|---|---|---|
| **TC01** | Bank of 8, fixed seed | Unit | 5 different questions drawn |
| **TC02** | Two seeds | Unit | Different draws |
| **TC03** | Shuffled alternatives | Unit | The correct answer follows its alternative |
| **TC04** | Wrong answer after shuffling | Widget | Feedback names the displayed letter |
| **TC05** | Finishing a quiz | Widget | Attempt saved with `questionIds` and the shown order |
| **TC06** | Reviewing a past attempt | Widget | Same questions and order as answered |
| **TC07** | Text with exactly 5 questions | Unit | All 5, in random order |
| **TC08** | Attempt with the wrong number of `questionIds` (emulator) | Security | Denied |
| **TC09** | Seed with 4 questions | Tooling | Refused before writing |

---

### 🔨 Status: split into 2 PRs (2026-12-18)
| PR | Scope | Status |
|---|---|---|
| **20a** | `QuizSession.draw` (5 questions, shuffled alternatives, injectable `Random`), `QuestionModel.withOptionOrder`, `AttemptModel.questionIds` + `optionOrders`, rules, the Progresso review with `questionsAsShown`, `StudentServices.newQuiz`, seed checks; question 1's alternative E replaced | 🧪 in review: TC01 ✅ TC02 ✅ TC03 ✅ TC04 ✅ TC05 ✅ TC06 ✅ TC07 ✅ TC08 ✅ TC09 ✅ (seed, manual); rules deploy and content seed after the merge |
| 20b | More questions for "Nova língua brasileira" (drafts for the advisor), seeded to production | ⬜ |

**Decisions (2026-12-18):**
- **Stored order:** one short string per question in `optionOrders`, e.g. `"20413"`: A showed the original alternative 2, B the original 0, and so on. Firestore has no lists inside lists; a string is readable in the console, and the rules check that there is one per question.
- **`answers` keep the letter the student saw** (0 = A). With `optionOrders`, the original alternative can be recovered when the teacher dashboard needs it.
- **The rules require both new fields:** once they are deployed, an app from before BL-20 can't save attempts. Nobody uses an old version before the pilot.
- **Attempts from before BL-20** (no `questionIds`) are reviewed with the first questions of the bank, in order, as the quiz showed them then.
- **Question 1:** "Nenhuma das anteriores." was replaced by "Pelo vocabulário muito diferente do usado em Portugal." (a draft for the advisor), because once shuffled, "anteriores" could appear as A. The seed now refuses alternatives like that ("Nenhuma das anteriores", "Todas as alternativas acima", "As alternativas A e C").
- **Tests:** the screens get the quiz from `StudentServices.newQuiz`. In the app it's `QuizSession.draw`; in the tests the default is no draw (every question in order, as written), and the BL-20 tests use a draw with a fixed seed.
