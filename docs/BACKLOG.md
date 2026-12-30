# 🗂️ DELTA Backlog

This file is the **source of truth** for the DELTA backlog. Jira (project DEL) is frozen as of 2026-11-08; new work is tracked only here.

Each item has a stable ID (`BL-xx`) used in branch names and commits. Detailed specs live in [tickets/](tickets/) (Context → BDD → Test Cases → QA Evidence).

## How to use this file
- **Moving an item:** cut its row from one status section and paste it into another. Update `Phase` when it changes.
- **Branch:** `BL-xx-short-name` (e.g. `BL-01-fix-auth-bugs`).
- **Flow:** branch from `main`, open the PR into `main` (decided 2026-11-27; `qa-testing` was retired). `main` is protected (2026-11-30): both CI checks must pass before merging, admins included.
- **Commit / PR:** `type(BL-xx): description` (e.g. `fix(BL-01): map invalid-credential error`). Put `Closes BL-xx` in the PR description.
- **Statuses** follow [QA_WORKFLOW.md](QA_WORKFLOW.md):

| Status | Meaning | GitHub label |
|---|---|---|
| 🧊 Icebox | Idea; not refined yet | — |
| 🗂️ Backlog | Refined, has a ticket, not planned | — |
| 📋 Ready | Planned for the current or next phase, meets the Definition of Ready | — |
| 🔨 In progress | Branch open, being built | — |
| 🧪 In QA | PR open, waiting for or in homologation | `qa:ready-for-test` / `qa:changes-requested` |
| ✅ Done | Merged into `main`, meets the Definition of Done | `qa:approved` |

**Definition of Ready:** has a ticket with BDD scenarios and test cases, dependencies are done or in the same phase, and an estimate.

**Definition of Done:** merged into `main`, CI green, every test case in the ticket passed, and QA evidence attached to the PR. Matching the [Screen Board](https://claude.ai/artifact/Wp9mzLhgPh8inAj36J4DiN) is only required from the 🎨 Layout phase on.

**Estimates** are story points (1, 2, 3, 5, 8). There's no measured velocity yet. Record points delivered at the end of each phase in the [Progress log](#-progress-log) and adjust.

---

## 🧭 Working agreement (2026-11-27)
- **Functionality first, layout last.** Phases 0–4 make every feature work. Visual work (theme, fonts, logo, Screen Board components, `go_router`, bottom navigation) waits for the 🎨 Layout phase.
- **Plain Material widgets until then.** Where tickets 06, 07, 08 and 12 describe Screen Board components (`PointsCard`, `TextCard`, spectrum bars…) or `go_router` routes, build only the behavior, with standard widgets and `Navigator`. The styling lands in BL-07.
- **No Riverpod for now (BL-06 postponed).** Each new feature gets a plain repository class (`ContentRepository`, `QuizRepository`, `ClassRepository`) passed in through the constructor, the same way `AuthGate` receives `authService`. BL-06 becomes an optional refactor after Phase 3.
- **Pair programming.** Code is drafted together and reviewed by Gustavo before it's applied.

---

## 🗺️ Roadmap

| Phase | Goal | Items (in order) | Points |
|---|---|---|---|
| **0 · Close what's open** | Finish the teacher role and clean up the repo | BL-19, BL-00 | 6 |
| **1 · Make what exists correct** | RF1 sign-up, RF2 login, RF3 profile work and are safe | BL-05, BL-01, BL-02, BL-03 | 13 |
| **2 · Student learning loop** | RF4 reading → RF5 quiz → result → progress; 5 random questions per attempt | BL-08, BL-09, BL-20 | 21 |
| **3 · Teacher** | New teacher profile (2026-12-18): no classes. Teachers **write texts** (5+ questions) that another teacher reviews before they're open to every student, and **evaluate the texts**: ratings and comments, reports, anonymous statistics | BL-12 (6 PRs, 12a–12f) | 13 |
| **4 · Safety and compliance** | Minors' privacy, account deletion, test gaps | BL-13, BL-04 | 10 |
| **🎨 Layout** | New visual identity, usability test, stores | BL-07, BL-10, BL-14 | 16 |
| *Optional* | Riverpod refactor, only if the plain repositories start to hurt | BL-06 | 8 |

### Step-by-step checklist

**Phase 0 · Close what's open**
- [x] **BL-19:** TC08 manual test ✅ · PR #9 merged into `main` ✅ · teacher audit ✅ (2026-11-30: 0 teachers in production)
- [x] **BL-00:** ✅ version `docs/` · ✅ PRs straight into `main` · ✅ branch cleanup · ✅ PR #10 merged (details [below](#bl-00--repo-housekeeping-no-ticket-file))

**Phase 1 · Make what exists correct**
- [x] **BL-05:** app connects with `--dart-define=USE_EMULATORS=true` · seed script `tool/seed_emulator.dart` · VS Code launch configs · README section · `delta-dev` postponed to BL-14
- [x] **BL-01:** `invalid-credentials` → `invalid-credential` · stop trimming passwords · delete the Auth user if the profile write fails · no fake `createdAt` · pt-BR messages and one generic login error
- [x] **BL-02:** ✅ login by e-mail only (decided 2026-11-30) · ✅ close the unauthenticated `list` on `users` · ✅ atomic `usernames/{username}` · ✅ legacy test accounts deleted · ✅ migration `--apply` + rules deploy + PR #13 merged
- [x] **BL-03:** ✅ rename the package to `delta_app` · ✅ project formatted · ✅ CI workflow (Flutter + rules jobs) · ✅ README tree · ✅ red CI proof (TC01/TC02, PR #15) · ✅ branch protection

**Phase 2 · Student learning loop**
- [x] **BL-08:** ✅ models + `ContentRepository` · ✅ content seed (TCC text + 5 questions, in production) · ✅ subjects → texts → reading → quiz (5 × 5) · ✅ quiz unlocks after reading · ✅ result screen with the grade · ✅ rules + tests · ❓ review the questions with the advisor
- [x] **BL-09:** ✅ 9a data, rules and game math (#22, rules deployed) · ✅ 9b save the result (#23) · ✅ 9c Progresso screen (#24) · ✅ 9d points card, weekly goal, "N de M lidos", chips (#25) · ✅ 9e "Continue lendo" and reading position (#26, rules deployed) · ❓ validate the levels with the advisor
- [ ] **BL-20:** ✅ 20a draw 5 questions, shuffle the alternatives, attempt fields, rules, Progresso review, seed checks (#27, rules deployed and content seeded; question 1's new alternative E awaits the advisor) · ⬜ 20b more questions for the TCC text (with the advisor)

**Phase 3 · Teacher**
- [ ] ~~**BL-11:** classes with a join code~~ **dropped 2026-12-18:** there will be no classes; the teacher profile is being redesigned
- [ ] **BL-12:** ✅ redesign validated (2026-12-18, ticket 08) · 🧪 12a text lifecycle, authorship and rules (teachers lose access to students' profiles and attempts; subjects only through the seed; in review, rules deploy and content seed after the merge) · ⬜ 12b Meus textos and the editor (5+ questions, checklist, "Enviar para revisão") · ⬜ 12c Para revisar (approve, request changes) · ⬜ 12d Biblioteca, ratings and comments · ⬜ 12e reports (the text leaves the students at once) · ⬜ 12f anonymous statistics per text

**Phase 4 · Safety and compliance**
- [ ] **BL-13:** privacy notice · "Excluir minha conta" · no personal data in analytics
- [ ] **BL-04:** fill test gaps (`QuestionScreen`, `ProfileScreen`) · coverage gate in CI

**🎨 Layout**
- [ ] **BL-07:** DELTA theme, fonts, logo, shared components, `go_router`, bottom navigation · apply the Screen Board to every screen
- [ ] **BL-10:** usability test with 5 ninth-graders
- [ ] **BL-14:** app ID, icon, splash, signing, App Check, hosting, stores

---

## 🔨 In progress

| ID | Item | Type | Pts | Phase | Depends on | Ticket | Was (Jira) |
|---|---|---|---|---|---|---|---|
| BL-20 | Question bank: 5 random questions per attempt (new draw on "Refazer"), shuffled alternatives, attempts store the drawn questions. 2 PRs: 20a ✅ (#27, rules deployed), 20b more questions (waiting for the advisor) | Story | 5 | 2 | BL-09 ✅ | [16](tickets/16-question-bank-random-draw.md) | — |
| BL-12 | Teacher profile without classes: write texts, peer review before publishing, ratings and comments, reports, anonymous statistics per text (redesigned and validated 2026-12-18). 6 PRs: 12a data and rules (in review; rules deploy and content seed after the merge), 12b–12f | Story | 13 | 3 | BL-09 ✅, BL-20a ✅ (#27) | [08](tickets/08-teacher-dashboard-content-editor.md) | DEL-11 (absorbs DEL-5, DEL-7, DEL-8) |

## 🧪 In QA

| ID | Item | Type | Pts | Phase | Depends on | Ticket | Was (Jira) |
|---|---|---|---|---|---|---|---|

## 📋 Ready — Phase 3

| ID | Item | Type | Pts | Phase | Depends on | Ticket | Was (Jira) |
|---|---|---|---|---|---|---|---|

## 🗂️ Backlog

| ID | Item | Type | Pts | Phase | Depends on | Ticket | Was (Jira) |
|---|---|---|---|---|---|---|---|
| BL-13 | Privacy notice and in-app account deletion | Story | 5 | 4 | BL-02 | [13](tickets/13-privacy-account-deletion.md) | — |
| BL-04 | QA safety net: QuestionScreen and ProfileScreen tests + coverage gate (AuthService tests started in BL-19) | QA | 5 | 4 | BL-01, BL-03 | [09](tickets/09-qa-safety-net.md) | — |
| BL-07 | Navigation with go_router, DELTA theme and shared components; apply the Screen Board | Story | 8 | 🎨 Layout | Phase 4 | [05](tickets/05-router-theme-validators.md) | DEL-15 |
| BL-10 | Usability test with 5 ninth-graders | UX research | 3 | 🎨 Layout | BL-07 | [11](tickets/11-usability-test.md) | — |
| BL-14 | Release readiness: app ID, name, icon, splash, signing, App Check, hosting, `delta-dev` project for testing on real phones (moved from BL-05) | Chore | 5 | 🎨 Layout | BL-03, BL-07 | [14](tickets/14-release-readiness.md) | — |
| BL-06 | Repository layer and state management with Riverpod (postponed 2026-11-27; optional) | Refactor | 8 | Optional | Phase 3 | [04](tickets/04-riverpod-repositories.md) | DEL-14 |

## 🧊 Icebox

| ID | Item | Why it's here | Was (Jira) |
|---|---|---|---|
| BL-11 | ~~Classes: create a class, join code, manage students~~ | **Dropped 2026-12-18:** there will be no classes. The teacher profile is being redesigned (new idea to be discussed) | DEL-6 + DEL-9 |
| BL-15 | Teachers favorite texts and quizzes (flagging became the reports in BL-12, 2026-12-18) | Needs BL-12 first, and a clear use case | DEL-10 |
| BL-16 | Teacher Profile epic (umbrella) | Not an item: DEL-1 groups T0 role (BL-19), T1 content + T2 quizzes (BL-12), T3 classes + T4 students (BL-11, dropped 2026-12-18), T5 grades (BL-12), T6 favorites (BL-15) | DEL-1 |
| BL-17 | Login with Google | From the TCC's future work; needs a privacy review for minors (BL-13) | — |
| BL-18 | Class ranking (opt-in, per class only) | From TCC §2.3; only after BL-10 shows students want it | — |
| BL-21 | Students report a text ("Algo errado neste texto?") | Left out of BL-12 (2026-12-18): teachers report first; letting minors report needs its own design (abuse, who sees the report) | — |

## ✅ Done

| ID | Item | PR | Merged into | Was (Jira) |
|---|---|---|---|---|
| BL-09 | Attempts with points, levels, streak and weekly goal (#22, rules deployed), saved when the result opens with "+N pontos" (#23), Progresso screen with history and review (#24), points card, weekly goal and reading counts on Matérias (#25), "Continue lendo" with the saved reading position (#26, rules deployed). Levels await the advisor's validation | #22–#26 | `main` (2026-12-18) | DEL-13 |
| BL-08 | Texts and quizzes from Firestore: data, rules and content seed (#17, in production), subjects and texts (#18), reading unlocked to the end (#19), 5 × 5 quiz (#20), result with grade and review (#21). Questions await the advisor's review | #17–#21 | `main` (2026-12-17) | DEL-12 |
| BL-03 | CI on every PR (Flutter + Firestore rules jobs), `main` protected, package renamed to delta_app, project formatted, README tree and clone steps | #14 | `main` (2026-11-30) | DEL-16 |
| BL-02 | Login by e-mail only, unique usernames (`usernames/{username}`, atomic batch), user list and `usuarios` closed, migration applied and rules deployed | #13 | `main` (2026-11-30) | DEL-18 |
| BL-01 | Fix bugs in the sign-up, login and profile flows: error codes, password trim, orphaned accounts, fake `createdAt`, pt-BR messages (manual evidence not collected) | #12 | `main` (2026-11-30) | DEL-17 |
| BL-05 | Local Emulator Suite: app connection, seed script, launch configs, README (`delta-dev` postponed to BL-14; TC01 and TC04 not run) | #11 | `main` (2026-11-27) | — |
| BL-00 | Repo housekeeping: PRs straight into `main`, merged branches deleted, `docs/` versioned | #10 | `main` (2026-11-27) | — |
| BL-19 | Finish the teacher role: pending approval, sign-up race, docs, tests (rules deployed 2026-11-08, TC08 passed 2026-11-27) | #9 | `main` (2026-11-27) | DEL-4 |
| — | User profile screen (RF3) | #3 | `main` | — |
| — | Teacher role and role-based access control (Teacher Profile T0) | #5 (KAN-5) | `main` (via #9) | DEL-4, DEL-20 |
| — | Role selection (Student / Teacher) on sign-up | #6 (KAN-13) | `main` (via #9) | DEL-22 |
| — | Standardize login validation and password toggle | #7 (KAN-15) | `main` (via #9) | DEL-21 |
| — | Widget tests for login and register screens | #8 (KAN-16) | `main` (via #9) | DEL-19 |

> ℹ️ PR #9 (BL-19) was merged into `main` on 2026-11-27. Because its branch was based on `qa-testing`, it also brought PRs #5–#8 into `main`. `qa-testing` is now behind `main` (see BL-00).

---

## BL-00 — Repo housekeeping (no ticket file)
- [x] ~~Get PRs #5–#8 into `main`~~: done through PR #9 (2026-11-27)
- [x] Branch flow: PRs go straight into `main`; `qa-testing` retired (2026-11-27)
- [x] `git checkout main && git pull`
- [x] Deleted merged branches locally and on GitHub (all had 0 commits missing from `main`): `KAN-5-…`, `KAN-13-…`, `KAN-15-…`, `KAN-16-…`, `feat/rf3-perfil-usuario`, `BL-19-teacher-role`, `qa-testing`, `master`
- [x] `docs/` is versioned: the `docs` line was dropped from `.gitignore`
- [ ] Optional: archive the DEL Jira project, with a note pointing to this file

> 💡 Lesson learned: "Discard" on untracked files in VS Code's Source Control deletes them (on Windows they go to the Recycle Bin). That happened to `docs/` on 2026-11-27 and it was restored from there.

---

## 📈 Progress log

| Phase | Dates | Planned pts | Delivered pts | Notes |
|---|---|---|---|---|
| 0 | 2026-11-08 → 2026-11-27 | 6 | 6 | BL-19 (#9) and BL-00 (#10). Teacher audit closed on 2026-11-30 (0 teachers) |
| 1 | 2026-11-27 → 2026-11-30 | 13 | 13 | BL-05 (#11), BL-01 (#12), BL-02 (#13), BL-03 (#14). Rules deployed, legacy test accounts removed, CI + branch protection on |
