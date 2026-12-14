# GymGen — Handoff

GymGen is a Flutter Android app (package `app.gymgen`) for memberships across several gyms. It has three roles: owner, trainer and member. The current branch is **`cloud-sync`**, worked on in the worktree `.claude/worktrees/member-redesign`. The server lives in `server/` (Hono + pg + Neon Postgres).

## Build / run
```bash
flutter test                      # 181 pass
flutter analyze                   # 5 info lints, no errors
flutter build apk --release --dart-define=DEMO=true --dart-define=API_URL=http://localhost:8787
cp build/app/outputs/flutter-apk/app-release.apk ~/Desktop/GymGen/dist/GymGen.apk
adb install -r ~/Desktop/GymGen/dist/GymGen.apk && adb reverse tcp:8787 tcp:8787
cd server && npx tsx --env-file=.env src/index.ts   # API on :8787 (DATABASE_URL in server/.env, never commit)
```
The release APK is not debuggable, so `run-as` fails. To see an app's data, look in Neon instead.

## Code map
- `lib/main.dart`, `features/launch.dart`, `features/shell.dart`. `shell` shows `PendingScreen` when `role != owner && !me.approved`.
- `lib/features/auth/auth.dart`: join and sign-in sheets.
- `lib/features/owner/{desk,more}.dart`: the owner desk (gym switcher, instants, people) and More (trainer code, fees).
- `lib/state/app_state.dart` (~2300 lines, Provider):
  - All app state lives here. It persists to SharedPreferences key `gymgen.v2`.
  - `join()` returns `String?`, which is an error reason or null.
  - `waitingIn(gymId)` gives the count of pending requests in a gym.
- `lib/state/gym_draft.dart`: the gym setup draft.
- `lib/api/`:
  - `api_client.dart` is the HTTP client.
  - `cloud_sync.dart` pushes the full state to `POST /v1/sync/state` after every save. It never pulls.
  - `desk_service.dart` is the desk API.
- `lib/logic/`: achievements, comeback, desk_code, fit, gym_clock, insights, reminders, streak. These are pure logic, covered by tests.
- `lib/models/models.dart`: compact JSON keys.
  - Person: `ok`=approved, `ow`=owner, `tr`=trainer, `tid`=trainerId, `gym`=gymId.
  - Gym: `tc`=trainerCode.
- `lib/widgets/`: common, deck, face, form_fields, photo, scan_frame, surface, walkthrough.
- `lib/data/`, `lib/services/{push,share}.dart`, `lib/platform/system.dart`, `lib/theme/app_theme.dart`.
- `server/src/`:
  - `app.ts` holds the routes.
  - The other files are auth, clock, db, index, migrate and secrets.
- Neon tables:
  - `device_state`: the latest JSON per device.
  - `device_events`: the column is `action`, not `kind`.
- Neon views: `synced_people`, `synced_gyms`.
- `test/`:
  - Test files: `*_test.dart` for gym_draft, gym_setup, insights, member, reminders, screens, security, state, streak and trust.
  - Seed data: `support/seed.dart`.

## Recent commits (cloud-sync)
| Commit | Change |
|---|---|
| f816b7b | Trainer join now says why it failed and lands in trainer mode. The gym switcher shows "N waiting". |
| d26a479 | Every save syncs to Neon. |
| df6cd31 | New logo. |
| 0e940ef | Present filter, editable fee plans, entry fee (0.9.21+52). |
| 8ced6a5 | Hide instants tile. |
| 30b3600 | Trainer work days. |

## Known gaps / next steps
1. **Cross-device sync (top priority).** Data is only ever pushed, so a join request made on phone A never reaches the owner on phone B.
   - Server: add a `GET /v1/sync/gym/:id` endpoint, or a pull of people and requests per gym.
   - App: in `AppState`, merge by id with last-write-wins, then poll or refresh it on the desk.
2. **Trainer code.** Trainers can't join until the owner sets one in More → Trainer code. Consider prompting for it during gym setup.
3. **People badge.** It counts only the current gym. Other gyms show their counts only in the switcher.
4. **Lint.** 5 info lints remain, for example `test/support/seed.dart:87` `use_null_aware_elements`.

## Rules (from the user)
- Commit locally; `git push` only when asked explicitly. Never force-push. Push to main only when asked.
- Use free services only, never paid ones.
- Never print or commit secrets or `.env`. Redact names and phones when printing data.
- Don't share `research/duolingo/screens/`.
- On the device: screencap only, no adb input injection.
- Product decisions:
  - The green ring means "in the gym" and grey means "not in the gym".
  - Owner instants are pinned first.
  - Add-ons appear on the You page only.
  - Weekly streak; leagues split by level; referrals need owner approval.
- Voice-input mishearings: "gem"=gym, "disk mode"=desk mode, "instance"=instants, "Nick 49"=gym code NIG49.
- Style: concise answers, no filler.
