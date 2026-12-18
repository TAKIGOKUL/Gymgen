# GymGen home-screen widgets: ideas

Nothing launcher sizes on this phone: **1×1**, **2×1**, **2×2** (the standard square), **4×1**, **4×2**.
House style to match the phone: black rounded tiles, dot-matrix numbers, one red accent.

## Member
| # | Widget | Shows | Tap | Sizes |
|---|---|---|---|---|
| 1 | **Week streak** | 🔥 Week count in dot-matrix, plus this week's goal circles | You | 2×2 |
| 2 | **Check in** | Scanner button. Turns green after today's visit. | Scanner | 1×1, 2×1 |
| 3 | **This week** | Goal circles Mon–Sun, done of goal, days left | Home | 4×1 |
| 4 | **Buddies** | Faces of buddies at the gym now, and buddy streaks | Buddies | 4×2 |
| 5 | **Quote of the day** | One quote from the quotes API, dot-matrix | Home | 4×2 |
| 6 | **Today's workout** | Level workout name, next 3 exercises, Start | Workout | 4×2 |
| 7 | **League** | Rank and points this week, gap to the next place | League | 2×2 |
| 8 | **Plan** | Days left on membership, Pay when due | Pay sheet | 2×1 |
| 9 | **Gym now** | How many are checked in (crowd level) and open/closed | Home | 2×2 |
| 10 | **Badge** | Newest badge coin and progress to the next | Badges | 1×1 |
| 11 | **Combo** | Streak + check-in + music on one tile | — | 4×2 |

## Owner
| # | Widget | Shows | Sizes |
|---|---|---|---|
| 12 | **Today at the gym** | Check-ins, ₹ collected, people inside now | 4×2 |
| 13 | **To do** | Join requests, UPI claims to confirm, overdue count | 2×2 |
| 14 | **Desk code** | Today's check-in code, big, for the front desk | 2×2 |

## Trainer
| # | Widget | Shows | Sizes |
|---|---|---|---|
| 15 | **Clients today** | Clients who came, and who is slipping | 4×2 |

## Suggested first three
1. **Week streak** (2×2): the habit engine, always visible. Duolingo's widget does the same job.
2. **Check in** (1×1 / 2×1): the most frequent action, one tap from the home screen.
3. **Buddies** (4×2): the social pull ("Arun is at the gym").

## How it would be built
- Native Android `AppWidgetProvider` + RemoteViews, in Kotlin under `android/app/src/main`.
- The app writes a small JSON snapshot (streak, week, buddies) for the widget whenever its state changes. No server call from the widget.
- The `home_widget` Flutter package bridges the two. Without it, a MethodChannel writes SharedPreferences.

## Widgets the user likes (reference set, 18 Dec 2026)
Sound escapes, Screen time (with usage), Pedometer, Custom battery, Collector, Battery, Away time, Claude (meter), Duet, Contacts, Conversation, Duolingo, Fold, Keep Notes, Photos, Spotify, Trailhead, YouTube Music. Several have their own distinct styles. Study their layouts and sizes before designing the next GymGen widgets.
