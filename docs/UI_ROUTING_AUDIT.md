# UI, routing and patient-data audit

Date: 2026-12-10 · Scope: Modules 1–4 (`lib/`), `firestore.rules`.
Nothing in the app has been changed yet; this is the starting point.

---

## 1. Patient data isolation bug — root cause

**Symptom.** A caregiver links a new patient B and opens B's *Life story and
memories*. The hub shows patient A's memories (A = the patient linked first).

**Root cause (confirmed in code).**
`LifeStoryHubScreen._loadHubData()`
(`lib/features/life_story/presentation/screens/life_story_hub_screen.dart:75-92`):

```dart
} else if (Firebase.apps.isNotEmpty) {          // caregiver view
  ...
  final patients = await CaregiverRepositoryImpl()
      .getLinkedPatientProfiles(caregiverId: firebaseUser.uid);
  if (patients.isNotEmpty) {
    final p = patients.first;      // <-- always the FIRST linked patient
    _patientName = p.name;
    _patientId = p.uid;            // <-- overwrites the patientId that was passed in
  }
}
```

The caregiver's *Linked patient* screen correctly passes B
(`Navigator.pushNamed(context, AppRoutes.lifeStoryHub, arguments: patient)`),
and `initState` stores B's id, but `_loadHubData` then **unconditionally
replaces it with `patients.first`** for every caregiver. The hub then:

- loads A's memories (`getMemories(patientId: A)`),
- passes A's id to every sub-screen it opens (library, timeline,
  relationship map, recall prompts, recall sessions/progress, new memory), so
  **new memories for B would be written under A**.

A caregiver with one patient never sees the bug, which is why it only appears
once a second patient is linked.

**Contributing problems (same family, fixed together):**

| # | Where | Problem |
|---|---|---|
| 2 | `life_timeline_screen.dart:154-165`, `relationship_map_screen.dart:100-110` | When no patientId arrives, they *guess* `patients.first`. |
| 3 | Route arguments are untyped `Map`s held in memory | On the web, reloading `/life-story-hub` loses the argument, so screens fall back to the guess in #2 (or to the caregiver's own uid). |
| 4 | `memory_library`, `life_timeline`, `relationship_map`, `recall_prompts`, `new_memory` | Default `_patientId = 'patient_rahim_khan'` / `'caregiver_1'` demo ids; `new_memory` can fall back to that demo id when saving. |
| 5 | `RecallPromptService`, `RelationshipGraphService` | App-wide singletons holding one unkeyed list (`_prompts`, `_nodes`). Screens clear them on load today, so they do not leak now, but any missed reset would show the previous patient's prompts/graph. |
| 6 | `MemoryRemoteDataSourceImpl._cachedMemories` | Static cache, correctly keyed by patientId (no leak), but never cleared on logout. |
| 7 | `RoleGuard` / `AuthStateService` | The cached profile is trusted without checking it belongs to the Firebase user currently signed in; logout clears it in 3 places by hand instead of one. |

**Firestore rules.** Life-story data lives under `users/{patientId}/memories`,
`/recallPrompts`, `/recallSessions`; reads need `ownsPatientData` or a
`caregiverPatientLinks/{caregiverId}_{patientId}` document, writes need the
link. A caregiver **cannot** read an unlinked patient. In this bug the
caregiver is legitimately linked to both A and B, so the rules cannot detect
that the app asked for the wrong one. **No rule change is needed.**

---

## 2. Screen inventory

Legend: **N** = named route, **M** = `MaterialPageRoute` push, **T** = tab inside
a shell (IndexedStack), **–** = not reachable. "Guard" = `RoleGuard` role.
"Colours" = hard-coded `Color(0x…)` / `Colors.x` occurrences / `TherapyColors` uses.

### Module 1 — authentication, profile, caregiver

| Screen | Route | Reached by | Guard | Colours | Notes |
|---|---|---|---|---|---|
| SplashScreen | `/` | app start | – | 4 / 5 / 0 | **Design reference.** Decides home by role. |
| LoginScreen | `/login` | N | – | 0 / 2 / 0 | **Design reference.** |
| SignupScreen | `/signup` (arg `UserRole` or `String`) | N | – | 0 / 2 / 0 | **Design reference.** Two arg types. |
| ForgotPasswordScreen | `/forgot-password` | N | – | 15 / 8 / 0 | **Design reference**, but has its own hex colours. |
| PatientDashboard (patient home) | `/adaptive-therapy` (alias `patientHome`) | N | patient | 0 / 1 / 0 | Route name is misleading; wraps `PatientTherapyShell`. 1 M push. |
| CaregiverDashboard (caregiver home) | `/caregiver-dashboard` | N | caregiver | 0 / 3 / 0 | Own logout code; bottom bar "Profile" pushes a route instead of switching tab. |
| LinkedPatientScreen | `/linked-patient` (arg `UserProfile`) | N | caregiver | 2 / 7 / 0 | 4 M pushes (reports, therapy dashboard, emotion history, recall progress). |
| LinkRequestsScreen | `/link-requests` | N | patient | 0 / 3 / 0 | |
| PatientProfileScreen | `/patient-profile` | N | patient | 0 / 6 / 0 | Own logout code + own confirm dialog. |
| CaregiverProfileScreen | `/caregiver-profile` | N | caregiver | 0 / 6 / 0 | Duplicate of the patient logout code. |
| HealthProfileScreen | `/health-profile` | N | any | 0 / 1 / 0 | |
| EmergencyContactsScreen | `/emergency-contacts` | N | any | 0 / 3 / 0 | |
| EditPatientProfileScreen | `/edit-patient-profile` (arg `UserProfile`) | N | any | 0 / 1 / 0 | |

### Module 2 — emotion analysis

| Screen | Route | Reached by | Guard | Colours | Notes |
|---|---|---|---|---|---|
| EmotionCheckInScreen | `/emotion-check-in` (map args) | N | patient | 6 / 1 / 0 | Opens history with an M push. |
| EmotionHistoryScreen | `/emotion-history` (map args) | N, M | any | 3 / 2 / 0 | |

### Module 3 — adaptive therapy / assessment (own `TherapyColors` palette)

| Screen | Route | Reached by | Guard | Colours | Notes |
|---|---|---|---|---|---|
| PatientTherapyShell | – | inside PatientDashboard | (patient) | 0 / 0 / 9 | Patient home content. |
| RecommendationHomeScreen, RecommendationTypesScreen, ProgressTrackingScreen | – | T in PatientTherapyShell | – | 5–18 therapy each | |
| AssessmentModule | `/assessment` (arg `TherapyModuleTab`) | N | patient | 0 / 0 / 4 | Own bottom bar `TherapyBottomNav`; 2 M pushes. |
| AssessmentHomeScreen, AssessmentReportsScreen | – | T in AssessmentModule; Reports also M from LinkedPatient | – | 10 / 3 / 11, 2 / 5 / 21 | |
| AssessmentSessionScreen / AssessmentResultsScreen | – | M | – | 1 / 3 / 10 | |
| AssessmentActivityScreen | – | inside session | – | **29 / 15 / 16** | Worst offender in Module 3. |
| CaregiverTherapyDashboardScreen | – | M from LinkedPatient | – | 1 / 1 / 13 | |
| CognitiveGameScreen, MemoryExerciseScreen, ActivityCompleteScreen, AssessmentActivitiesScreen | – | **unreachable** (tests only) | – | | Kept: covered by tests. |
| ActivityDetailScreen, RelaxationExerciseScreen, WellnessTipsScreen | – | **unreachable, no tests** | – | | Dead code. |
| `therapy_main.dart` (AdaptiveTherapyPreviewApp) | separate entry point | – | – | | Dead preview app. |
| `adaptive_therapy_module.dart` (TherapyPhoneFrame) | – | tests only | – | | |

### Module 4 — life story (own colours, own `LifeStoryBottomBar`)

| Screen | Route | Reached by | Guard | Colours | Notes |
|---|---|---|---|---|---|
| LifeStoryHubScreen | `/life-story-hub` (arg `UserProfile` **or** `Map`) | N | **none** | 12 / 19 / 0 | **Bug source (§1).** 1 M push. |
| MemoryLibraryScreen | `/memory-library` (map) | N | **none** | 10 / 10 / 0 | |
| LifeTimelineScreen | `/life-timeline` (map) | N | **none** | 14 / 10 / 0 | Guesses patient (§1 #2). |
| RelationshipMapScreen | `/relationship-map` (map) | N | **none** | **30 / 16 / 0** | Guesses patient (§1 #2). |
| RecallPromptsScreen | `/recall-prompts` (map) | N | **none** | 19 / 18 / 0 | 2 Scaffolds. |
| NewMemoryScreen | `/new-memory` (map) | N, M (edit) | **none** | 18 / 22 / 0 | Can save to demo id. |
| RecallSessionScreen | – | M | – | 10 / 11 / 0 | |
| RecallProgressScreen | – | M (hub, LinkedPatient) | – | 4 / 1 / 0 | |

Totals in screens: **~225 hard-coded hex colours (~470 across all of `lib/features`), ~210 `Colors.x` uses, ~200
`TherapyColors` uses** across screens; **3 bottom-bar widgets**
(`CogniCareBottomBar`, `LifeStoryBottomBar`, `TherapyBottomNav`).

---

## 3. Inconsistencies found

**Design**
1. Three palettes: `AppColors` (brand), `TherapyColors` (Module 3, near-duplicate
   values such as `navy = titleNavy`, `tealDark = brandTeal`, different
   `primary`), plus per-screen hex colours in Module 4 and forgot-password.
2. Three bottom bars with different items, sizes and active styles; Life Story
   uses a third, patient/caregiver-specific bar.
3. Headers: plain `AppBar`, custom gradient headers and hand-made rows coexist.
4. Dialogs: some `AlertDialog` with theme, some with hard-coded red buttons;
   logout confirmation exists twice and is missing on the caregiver dashboard.
5. Empty / loading / error states: `AppEmptyState`, `AppLoader`,
   `AppErrorWidget` exist but many screens build their own.
6. No spacing / radius / text-style tokens; values are typed inline.
7. Theme lacks SnackBar, Chip, BottomSheet and NavigationBar settings, so
   screens style them by hand.

**Routing**
1. `MaterialApp(routes:)` table with untyped `Map` arguments; `lifeStoryHub`
   accepts two argument shapes; `signup` two.
2. 10 `MaterialPageRoute` pushes bypass the route table (no URL, no reload,
   no guard).
3. All 6 life-story routes have **no `RoleGuard`**.
4. No `onUnknownRoute`; an unknown URL on the web shows Flutter's error page.
5. Route names do not match screens (`/adaptive-therapy` is the patient home).
6. Logout implemented 3 times; only some clear `AuthStateService`; none clear
   cached patient data.
7. Web reload loses all in-memory arguments (patient id, read-only flag).
8. Dead code: `therapy_main.dart`, 3 unreachable unused screens, two typo
   files (`app_constatnts.dart`, `firestore_constatnts.dart`) that only
   re-export the correct ones.

---

## 4. Plan

Order: data bug → shared design system & router → Module 1 → 2 → 3 → 4.
`flutter analyze` and `flutter test` after each step. No new packages.
No Firestore rule changes. Nothing committed.

**Step 1 — data isolation fix (first).**
- Hub: never overwrite a patientId that was passed in. Caregiver without a
  patient → show "Choose a patient" empty state (never guess).
- Remove the `patients.first` guesses in timeline / relationship map and the
  demo-id fallbacks; a missing id shows an error/empty state instead.
- One `PatientContext` source: the patient's own uid, or the caregiver's
  *explicitly selected* linked patient; every life-story screen takes it.
- Recall prompt / relationship graph services become per-screen instances.
- `AuthStateService.signOut()` / sign-in clear all cached patient state
  (memory cache, selected patient), and `RoleGuard` reloads the profile when
  it belongs to a different uid.
- Tests: patient A with memories, B linked to the same caregiver; B sees an
  empty state, switching A ↔ B shows each one's data; new memory for B is
  saved under B.

**Step 2 — design system.** Extend `AppColors` (merge `TherapyColors` values
into brand tokens, keep `TherapyColors` as a thin alias during migration then
remove), add `AppSpacing`, `AppRadius`, `AppTextStyles`; complete `AppTheme`
(AppBar, Card, Dialog, SnackBar, Chip, BottomSheet, NavigationBar). Shared
`AppScaffold` (gradient backdrop + header like login/signup), one
`AppBottomNav` configured per role, `AppDialogs` (confirm / logout),
standard loading / error / empty widgets.

**Step 3 — router.** `onGenerateRoute` with typed argument classes;
`AppNavigator` helper (`toLifeStory(patient)`, `toHome()`, `logout()` …);
patient-scoped URLs such as `/patients/<id>/life-story` so a reload keeps the
patient; guards on every private route (caregiver must be linked to that
patient, checked against the linked list); `onUnknownRoute` page; login /
logout use `pushNamedAndRemoveUntil`. Old route names kept as redirects
where tests use them.

**Steps 4–7 — Modules 1–4.** Move each screen onto the shared scaffold,
tokens and bottom bar; replace `MaterialPageRoute` pushes with
`AppNavigator`; remove hard-coded colours; check phone and web widths.

**Clean-up.** Remove `therapy_main.dart`, the two typo re-export files and the
three unreachable untested screens (ActivityDetail, RelaxationExercise,
WellnessTips). Screens that are unreachable but tested are kept.

---

## 5. Data isolation fix — what changed (Step 1 done)

- `lib/features/life_story/data/patient_scope.dart` (new): the one rule for
  which patient a life-story screen uses: the patient passed in, else the
  signed-in patient themself, else **none** (never "first linked patient",
  never a demo id in the real app).
- Hub, library, timeline, relationship map, recall prompts, recall session
  and new memory all use it. The hub no longer overwrites the patient it was
  opened for; timeline and map no longer guess.
- No patient → `NoPatientView` empty state; New memory refuses to save.
- `RecallPromptService` / `RelationshipGraphService` are now one instance per
  screen instead of app-wide singletons.
- `AuthStateService.logout()` is the single sign-out (used by caregiver
  dashboard, caregiver profile, patient profile). Changing the signed-in
  account (sign in, sign out, splash restore) clears the memory cache, whose
  offline fallback could otherwise return a previous account's cached list.
- `RoleGuard` only trusts the cached profile if it belongs to the Firebase
  user signed in now.
- Firestore rules: unchanged.

Automated: `test/patient_data_isolation_test.dart` (B sees none of A's
memories; switching A → B → A; library/timeline/map read only B; a memory
added for B is saved under B; services not shared).

### Manual two-patient test (real Firebase)

1. Create patient **A**, caregiver **C**. C sends a link request, A approves.
2. As C: open A → Life story → add 2 memories (one tagging a person).
3. Create patient **B**. C links B, B approves.
4. As C: dashboard → open **B** → Life story. Expect "No memories yet", and
   Library, Timeline, Relationship map and Recall prompts all empty.
5. Add one memory for B. Go back, open **A** → Life story: A shows only its 2
   memories. Open **B** again: only B's memory.
6. Sign in as **B**: Life story shows only B's memory. Sign in as **A**:
   only A's 2.
7. Sign out, sign in as C again: data still correct per patient (no stale
   list from the previous account).
8. In the Firebase console, confirm B's memory is under `users/<B uid>/memories`.

## 6. What changed (all modules done)

**Design system** — `AppColors` (tokens), `app_tokens.dart` (`AppSpacing`, `AppRadius`,
`AppTextStyles`), `AppTheme` (app bar, cards, dialogs, snackbars, chips, sheets, nav bar,
buttons, switches). Shared widgets: `AppScaffold` / `AppPageHeader` / `AppBackButton` /
`AppLoadingView` / `AppLogoutButton`, `AppDialogs` (confirm, message, sheet),
`AppBottomNav` (one per role: patient Home · Memories · Check-up · Profile, caregiver
Home · Profile). `TherapyColors`, `TherapyBottomNav`, `therapy_main.dart` and the two
misspelt constants files were deleted. Remaining `Color(0x…)` literals are illustration /
painter art, the auth screens' decorative backgrounds (the visual reference, kept as is)
and a few one-off accent shades with no close token.

**Routing** — one `onGenerateRoute` (`AppRoutes.pageFor`) with typed args
(`PatientArgs`, `MemoryEditArgs`, `SignupArgs`, `AssessmentArgs`,
`AssessmentSessionArgs`), `?patient=<uid>` in patient-scoped URLs so reloads keep the
patient, `RoleGuard` on every private route (login redirect, wrong role → own home,
foreign/unlinked patient → own home), `NotFoundScreen` for unknown routes, legacy paths
redirected. `AppNavigator` is the single helper (push, toPatient, toMemoryForm, resetTo,
signedIn, confirmSignOut, back). Login/signup/logout reset the stack. The only
`MaterialPageRoute` left outside the router is the memory-edit fallback used when a
custom repository is injected (widget tests).

The therapy screens (types, activity detail, relaxation, cognitive game, memory exercise,
wellness tips, complete) had lost their routes in an earlier commit; they are reachable
again under `/therapy/...` (patient only). The check-up session and results are routes
(`/assessment/session`, `/assessment/results`).

## 7. Manual test checklist

Run `flutter run -d chrome` (and once on a phone/emulator).

**Patient**
- [ ] Log in → lands on `/#/patient-home`; browser back does not return to login.
- [ ] Bottom nav: Home, Memories, Check-up, Profile each open; Home resets the stack.
- [ ] Emotion check-in → history; back returns.
- [ ] Check-up: switch Check-up / My progress; start a session, finish it → results → Done
      returns to Check-up with the new report listed.
- [ ] Therapy: types → an activity → start → complete → back home.
- [ ] Memories: Overview / Relatives / Activities chips; recall session opens.
- [ ] Profile → edit profile, health profile, emergency contacts; back works.
- [ ] Type `/#/caregiver-home` in the URL → redirected to patient home.
- [ ] Logout (confirm dialog) → login; browser back stays on login.

**Caregiver**
- [ ] Log in → `/#/caregiver-home`; open a linked patient → `/#/patient?patient=<uid>`.
- [ ] From the patient page: reports, therapy plan, life story, recall progress, health
      profile, emergency contacts, emotion history, edit profile — each opens and back works.
- [ ] Life story: Overview / Library / Timeline / Map / Recall chips keep the patient;
      Add memory, edit memory, delete memory (confirm dialog).
- [ ] Link requests: accept / remove (confirm dialog).
- [ ] Type a patient-only URL (e.g. `/#/emotion-check-in`) → redirected to caregiver home.
- [ ] Change `?patient=` to an unlinked uid → redirected to caregiver home.

**Reload (F5) on each, both roles where it applies** — `/#/patient-home`,
`/#/caregiver-home`, `/#/patient?patient=<uid>`, `/#/life-story?patient=<uid>`,
`/#/life-story/timeline?patient=<uid>`, `/#/assessment`, `/#/therapy/types`,
`/#/edit-profile?patient=<uid>`, `/#/no-such-page` (shows "Page not found"). Each keeps the
page (or the right fallback), still checks login and role, and the back button goes home.

**Logged out** — open any private URL → login.

**Two-patient isolation** — follow §5 "Manual two-patient test".

**Responsive** — Chrome DevTools at 360 × 640 and at 1440 wide: no yellow/black overflow
stripes; content stays centred at ≤ 640 px on wide screens.
