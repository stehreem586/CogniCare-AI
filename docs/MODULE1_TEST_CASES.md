# Module 1 – User Authentication & Health Profile Management: Test Cases

Automated: `flutter test test/unit test/caregiver_signup_test.dart`
Manual cases below are run against the Firebase project after `firebase deploy --only firestore:rules`.

| ID | Feature | Scenario | Expected result |
|----|---------|----------|-----------------|
| TC-01 | FE-1 | Sign up as patient with valid data | Account created, verification email sent, patient home opens |
| TC-02 | FE-1 | Sign up as caregiver | Caregiver dashboard opens; `users/{uid}.role == "caregiver"` |
| TC-03 | FE-1 | Sign up with password `weak` | Blocked: "at least 8 characters" |
| TC-04 | FE-1 | Sign up with already-used email | "An account already exists with this email address." |
| TC-05 | FE-1 | Sign up when Firestore write fails | Auth account is rolled back; email can be reused |
| TC-06 | FE-1 | Login with wrong password / unknown email | Same generic message for both (no account enumeration) |
| TC-07 | FE-1 | Login, close app, reopen | Session restored, correct home screen by role |
| TC-08 | FE-1 | Patient opens `/caregiver-dashboard` | Redirected to patient home (RoleGuard) |
| TC-09 | FE-1 | Signed-out user opens a private route | Redirected to login |
| TC-10 | FE-1 | Forgot password | Reset email sent |
| TC-11 | FE-2 | Edit profile with phone `abcdefghij` | Rejected |
| TC-12 | FE-2 | DOB in the future / 2024-02-31 | Rejected |
| TC-13 | FE-2 | Save valid name, phone, DOB | Saved; `createdAt` unchanged |
| TC-14 | FE-3 | Save dementia stage, history, notes | Persisted; >2000 chars rejected |
| TC-15 | FE-3 | Add / edit / delete emergency contact | Live list updates |
| TC-16 | FE-4 | Caregiver sends link request | Request stored; caregiver still sees NO patient data |
| TC-17 | FE-4 | Patient approves request | Link created, request removed, caregiver sees patient |
| TC-18 | FE-4 | Patient declines request | Request removed, no access |
| TC-19 | FE-4 | Linked caregiver edits patient profile + health info | Saved |
| TC-20 | FE-4 | Patient removes caregiver | Caregiver loses access immediately |
| TC-21 | FE-5 | Caregiver writes a link doc directly (Rules Playground) | `permission-denied` |
| TC-22 | FE-5 | User creates `userLookup/{someone-else's-email}` | `permission-denied` |
| TC-23 | FE-5 | Unlinked caregiver reads patient `healthProfile` | `permission-denied` |
| TC-24 | FE-5 | Change `users/{uid}.role` after creation | `permission-denied` |
| TC-25 | FE-5 | Write `healthProfile` with unknown field or stage `Severe` | `permission-denied` |
