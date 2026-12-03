# GymGen

Gym app for members, trainers and gym owners. Gyms pay monthly; members join with their gym's code. One hand-picked shop serves every gym.

This is a **demo**: sample data, stored only on the phone, no server, no real payments, no camera scan and no notifications.

| Folder | What is in it |
|---|---|
| `lib/logic/streak.dart` | Every habit rule: streaks, freezes, goals, badges, alerts |
| `lib/logic/insights.dart` | Suggestions: next move, goal changes, busy hours |
| `lib/state/app_state.dart` | All actions, each with its permission check |
| `lib/data/` | Sample gyms, people, workouts and products |
| `lib/features/` | Screens by role |
| `test/` | Streak, data, permission and screen tests |

Build the signed demo APK: `./tool/build_demo.sh` (output: `dist/GymGen-demo.apk`).
Run on a phone while developing: `flutter run --dart-define=DEMO=true`.
Without `DEMO=true` there is no sample data and no role switching.

Read `SECURITY.md` before adding the server.
