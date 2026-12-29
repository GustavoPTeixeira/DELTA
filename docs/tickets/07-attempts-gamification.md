# BL-09 — Save attempts, points and student progress (gamification)

| Jira field | Value |
|---|---|
| **Summary** | Save attempts, points and student progress (gamification) |
| **Issue type** | Story |
| **Priority** | Medium |
| **Story points** | 8 |
| **Epic** | DELTA v2 — Post code review |
| **Labels** | `enhancement`, `rf5`, `gamification` |
| **Blocked by** | Ticket 6 (texts and quizzes in Firestore) |
| **Branch** | `BL-09-attempts-gamification` |
| **Commit / PR** | `feat(BL-09): <description>` |
| **References** | 2019 TCC, section 2.3 (gamification) · [DELTA Screen Board](https://claude.ai/artifact/Wp9mzLhgPh8inAj36J4DiN) (Matérias, Resultado, Progresso) · [DELTA Build Spec](https://claude.ai/artifact/H8W2ACfFF4hDGyNkebxwma) (Behavior rules, `delta_rules.dart`) |

## 📖 Context and Business Rules
Today the quiz result is lost when the screen closes. The TCC defines gamification (section 2.3) as using **points, levels, goals set by the user, and rankings** to engage students. This ticket saves attempts and delivers the student side. The teacher dashboard is Ticket 8.

**Data model:**
```
users/{uid}/attempts/{attemptId}
  subjectId, textId, textTitle, correct, total, answers: [int] (5),
  pointsEarned, finishedAt

users/{uid}
  + weeklyGoal (int, 1–7, default 3)

users/{uid}/reading/{subjectId__textId}        (9e, one document per text)
  subjectId, textId, textTitle, progress (0.0–1.0), updatedAt
```

**Business rules** (values from the Build Spec, `delta_rules.dart`):
- The attempt is saved **as soon as the result screen opens**, so closing the app doesn't lose the result. "Refazer" creates a new attempt. Leaving mid-quiz saves nothing.
- **Points:** 10 per correct answer (`pointsPerCorrectAnswer`). The student's total is the sum of their attempts.
- **Levels** (the path of light): Faísca 0, Feixe 200, Prisma 550, Espectro 1000 points. ⚠️ Validate these values with the advisor before merging.
- **Streak:** consecutive days with at least one finished attempt.
- **Weekly goal:** the student sets their own goal of 1 to 7 texts per week (default 3). The week starts on Monday.
- **Ranking:** there will be no public ranking. If one is added later, it must be per class and opt-in, because the users are minors.
- Students can only create and read their own attempts, and can't edit or delete them.

**Scope:**
1. `QuizRepository` with `saveAttempt` and `watchAttempts(uid)`, and Firestore rules for `attempts` (create only by the owner, no update/delete, validated fields; readable by the owner and by teachers, for Ticket 8).
2. The `update` rule on `users/{uid}` also accepts `weeklyGoal` (integer from 1 to 7).
3. **Resultado:** show "+N pontos" next to the grade and save the attempt when the screen opens.
4. **Matérias:** `PointsCard` with points, the level badge, the spectrum-gradient bar and the goal row ("Meta da semana" + 3 dots + "Alterar").
5. **Textos da matéria:** best-score chip on `TextCard` (e.g. "✓ 4/5").
6. **Progresso** (bottom navigation tab, `/progress`), the only place in the app for progress:
   - summary with 3 numbers: points, texts read, days in a row
   - `LevelTrack` (Faísca → Feixe → Prisma → Espectro), with the filled part drawn to scale and "Faltam N pontos para …"
   - attempt history (`HistoryItem`), newest first; tapping one opens its result
   - the profile has no "Meu progresso" tab
7. Unit tests for `levelFor`, points, streak and goal progress.
8. **Moved from BL-08 (decided 2026-12-17)**, because it needs the progress this ticket saves:
   - **Matérias:** "N de M lidos" and a progress bar on each subject; the **"Continue lendo"** card at the top opens the last text in progress and disappears when nothing is in progress
   - **Textos da matéria:** the first chip on each text shows "Lendo · 38%", "Novo" or the best score
   - **Leitura:** reopening a text continues at the saved position

---

### 🎯 User Stories & Acceptance Criteria (BDD)

#### Scenario 1: The result is saved
- **Given** I answered the 5 questions of a text and got 4 right
- **When** the result screen opens
- **Then** an attempt with `correct: 4, total: 5, pointsEarned: 40` is written
- **And** my points go up by 40

#### Scenario 2: Leveling up
- **Given** I have 520 points (Feixe level)
- **When** I finish a quiz with 4 correct answers
- **Then** I have 560 points and the badge shows "Nível 3 · Prisma"

#### Scenario 3: Weekly goal
- **Given** I set a goal of 3 texts
- **When** I finish my second text of the week
- **Then** the goal row on the points card shows 2 of 3 dots filled
- **And** when I tap "Alterar", I can pick a value from 1 to 7

#### Scenario 4: A student sees their own history
- **Given** I made 4 attempts
- **When** I open the Progresso tab
- **Then** I see all 4, newest first, with date, text, subject and score

#### Scenario 5: A student can't see or change another student's data
- **Given** I am a student
- **When** I try to read `users/{otherUid}/attempts` or edit one of my attempts (through the SDK)
- **Then** the operation is denied

---

### 🧪 Test Case Matrix (QA Guide)

| ID | Scenario | Type | Expected Result |
|---|---|---|---|
| **TC01** | Opening the result screen | Happy path | Attempt written with the correct fields |
| **TC02** | Redo and finish again | Happy path | Two separate attempts |
| **TC03** | Leaving mid-quiz | Edge | No attempt written |
| **TC04** | Going from 549 to 550+ points | Edge | Level changes to Prisma |
| **TC05** | Setting the goal to 0 or 8 | Negative | Value rejected (UI and rule) |
| **TC06** | Streak with a day without attempts | Edge | Streak resets to 1 |
| **TC07** | Student history | Happy path | Ordered by `finishedAt` desc |
| **TC08** | Student reads another student's attempts (emulator) | Security | Denied |
| **TC09** | Student edits or deletes their own attempt (emulator) | Security | Denied |
| **TC10** | Unit tests for points, levels, streak and goal | Automated | Expected values |
| **TC11** | Closing the app on the result screen | Edge | Attempt already saved on reopen |
| **TC12** | Progresso tab with 340 points | UI review | Level track on Feixe, 40% of the way to Prisma |
| **TC13** | "Continue lendo" (was BL-08 TC15) | Happy path | Shows the text in progress and opens at the saved position; disappears when nothing is in progress |
| **TC14** | "N de M lidos" on a subject | Happy path | Counts the texts with a finished attempt |

---

### 📸 Evidence Requested from QA
- [ ] Screenshot of the attempt document in Firestore after TC01
- [ ] Screenshots of Matérias (points and goal), the result screen with points, and the Progresso tab
- [ ] Output of the rules test suite (TC08 and TC09)
- [ ] Record of the level validation with the advisor
- [ ] Confirmation of the test environment (Android/Emulator/Windows/Web)

---

### ✅ Status: done in 5 PRs, #22–#26 (4 decided 2026-12-17; 9e split from 9d 2026-12-18)
| PR | Scope | Status |
|---|---|---|
| **9a** | Data and rules: `AttemptModel`, `ProgressRepository` (save, history, weekly goal), `UserModel.weeklyGoal`, rules for `users/{uid}/attempts` and `weeklyGoal`; the game rules in `lib/logic/gamification.dart` | ✅ #22 (rules deployed 2026-12-18): TC04 ✅ TC05 ✅ TC06 ✅ TC07 ✅ TC08 ✅ TC09 ✅ TC10 ✅ TC12 (math) ✅ |
| **9b** | Save the attempt when the result opens; "+N pontos" on the result and "Boa! +10 pontos" in the quiz | ✅ #23: TC01 ✅ TC02 ✅ TC03 ✅ (`result_screen_test`, `student_flow_test`); TC11 is a manual test on a phone |
| **9c** | Progresso screen (summary, level track, history), opened from an icon on Matérias until BL-07 adds the bottom bar | ✅ #24: Scenario 4 ✅ TC07 ✅ TC12 ✅ (`progress_screen_test`, `gamification_test`, `quiz_session_test`) |
| **9d** | Progress on the screens: points card + weekly goal on Matérias ("Alterar" 1–7), "N de M lidos" per subject, "✓ 4/5" / "Novo" chips on the texts | ✅ #25: Scenario 3 ✅ TC05 (screen) ✅ TC14 ✅ (`content_screens_test`, `gamification_test`, `progress_repository_test`) |
| **9e** | "Continue lendo", the "Lendo · 38%" chip and reopening a text at the saved position (TC13): a new Firestore collection for the reading position (saved when leaving the reading screen), its rules and a deploy | ✅ #26 (rules deployed 2026-12-18): TC13 ✅ (`content_screens_test`, `reading_screen_test`, `reading_progress_test`, `progress_repository_test`, `firestore_tests/reading.test.js`); TC13 on a phone is a manual test |

**Decisions (2026-12-17):** points and levels stay in one constants file (`gamification.dart`) and still need the advisor's validation before the pilot. The streak stays alive through the current day: it only breaks after a whole day without an attempt.

**Known limit:** the rules make each attempt *coherent* (points = right answers × 10, answers = number of questions, server time), but not *honest*: students can read the correct answers, so someone who programs could save "5 de 5". Preventing that needs the server to grade the quiz (a Cloud Function, Blaze plan). Accepted for the TCC pilot.

**Teachers:** since BL-12 (12a), only the student reads their attempts; teachers see anonymous statistics per text instead (12f). The classes plan (BL-11) was dropped on 2026-12-18.

**9b notes:** the screens now receive one `StudentServices` (uid + content, progress and reading services), created once by `AuthGate`, instead of separate parameters: the idea Riverpod (BL-06) would automate. The result screen saves the attempt in `initState` without waiting for the server (offline, Firestore queues the write on the device); if the save fails, a warning offers "Tentar novamente". The quiz feedback says "Boa! +10 pontos", using `pointsPerCorrectAnswer`.

**9c notes:** the Progresso screen listens to the attempts and calculates everything from them (`totalPoints`, `textsRead`, `streakDays`, the level functions), so nothing extra is stored and the numbers can't drift from the history. Tapping a past attempt rebuilds it with `QuizSession.review` and opens `ResultScreen(reviewOnly: true)`: no new attempt is saved, and the only action is "Voltar". The screen opens from a "Meu progresso" icon on Matérias until BL-07 adds the bottom bar.

**Next (BL-20):** attempts will also store which questions were drawn (`questionIds`) and the order of the alternatives shown, so the Progresso review rebuilds exactly what the student answered once texts have more than 5 questions.

**9d notes:** split on 2026-12-18 so 9d needs nothing in production (it only reads the attempts and the weekly goal that already exist); the reading position, which needs a new collection, rules and a deploy, moved to **9e**. Matérias listens to the attempts and to the weekly goal (`ProgressRepository.watchWeeklyGoal`); each subject listens to its own published texts for the "M" of "N de M lidos". New pure functions: `bestAttemptByText` and `textsReadIn`.

**9e notes:** the position is saved as a share of the text (0.0 at the top, 1.0 at the end), not in pixels, so it reopens at the same point on any screen and text size, and the same number feeds the "Lendo · 38%" chip. The reading screen saves it in `dispose()` without waiting for the network, only when the student moved at least 1% (`shouldSaveReadingPosition`). A text is **in progress** while it has a position and no attempt; read to the end without the quiz still counts, so the card takes the student back to the unlocked button. An answered text opens at the top, to read again. "Continue lendo" opens the subject's texts and the reading screen on top of them, so "Voltar aos textos" and "Próximo texto" on the result still find `/textos`. The rules let only the owner read and write the positions (teachers don't need them: LGPD minimization), check that the document ID is `subjectId__textId`, that `progress` is from 0 to 1 and that `updatedAt` is the server's time; nobody deletes. **Known limit:** closing the app in the middle of a text doesn't save the position (`dispose()` doesn't run); an `AppLifecycleListener` can add that later.
