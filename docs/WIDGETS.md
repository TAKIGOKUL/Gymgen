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

## Borrowing their UI for GymGen (from the widget picker, 18 Dec 2026)
| Their widget | What makes it good | GymGen use |
|---|---|---|
| Away time (Nothing) | Blue bar blocks fill as time passes | **Week bar**: a block per gym visit, filling toward the weekly goal; or rest-timer blocks between sets |
| Collector (Nothing) | One cut-out photo sticker | **Progress photo / PR card**: latest gym selfie or badge as a sticker on the home screen |
| Clock (Nothing) | One big analog hand on a black circle | **Gym hours dial**: hand points to now, an arc shows open hours and the user's usual time |
| Breathing break (Nothing) | Animated rings, a single action | **Rest-day stretch**: a 1-tap 2-minute mobility routine on rest days |
| Duolingo 2×1 / 4×2 | Big streak number, checks per day, mascot mood | **Week streak** with day checks; mascot/colour gets anxious when the streak is at risk |
| Fold 3×3 | Bank balance big, last transaction under a rule | **Membership card**: days left big, last payment and next due below |
| Fold 2×2 "Today · Weekly · Monthly" | One number, switchable period | **Visits** today/week/month, chosen in widget settings |
| Claude / Claude Meter | Usage meter vs limit | **Weekly goal meter**: visits used vs goal, with reset day |
| Claude Duet | Two people side by side | **Buddy duo**: you and your gym buddy's streaks face to face |
| Keep Notes | Checklist on the home screen | **Today's workout checklist**: tick exercises without opening the app |
| Trailhead | Points, rank and badges | **League card**: rank and points, gap to next place |
| Photos | Rotating memories | **On this day**: a past PR or photo from a month ago |
| Spotify / YouTube Music | Now-playing with controls | **Workout player**: current exercise, set count, next/rest controls |
| Screen time / Pedometer | Ring of use vs goal | **Activity ring**: steps plus gym minutes this week |

## Customisation plan
One widget per purpose (Streak, Quote, and later Membership and Buddy). On placement a settings screen picks:
- Theme: Dot (Nothing black + red) or Green (GymGen)
- Content: streak shows week dots or a meter; quote filter by athlete, person or character
Long-press → Reconfigure changes it later.

## Away Time, studied (screenshots 18 Dec 2026)
- **Anatomy**: a timeline track (a day, left→right) with blue blocks where time was "away", tick marks for the hours, a thin white "now" cursor, a muted label, one big serif number, one blue asterisk accent.
- **Sizes**: 1×1 dot-matrix number only · 2×1 number + label · 2×2 track + number · 4×2 full track with hour ticks.
- **Why it works**: one number, one picture of the day, no buttons. Time made visible at a glance.

GymGen uses for the same design:
1. **Gym time**: track = this week (Mon→Sun); a block for each visit, its width = time spent; cursor = now; number = "4h 10m this week".
2. **Gym crowd**: track = gym open hours; blocks = busy hours from check-ins; cursor = now → pick a quiet time.
3. **Rest timer**: track fills during the rest between sets; number = time left.
4. **Fee cycle**: track = the membership period; filled = days used; number = "12 days left".
5. **Owner day**: track = today; a block per check-in; number = check-ins today.
Sizes as theirs: 1×1 number, 2×1 number + label, 2×2 and 4×2 with the track. Accent: GymGen green (or red in Dot style) instead of blue.

## Trailhead, studied (18 Dec 2026)
- **Ranks 2×2**: rank badge on a curved band at the top, three stacked stats (Badges, Points, Trails) below.
- **Activity Streaks 2×2**: flame + big week number, "Week Streak" label, mascot filling the bottom half.
- **Ranks 5×2**: badge, three stat columns, a progress bar from this rank to the next with the next badge riding it, then "Earn 33 more badges and 5,700 more points to reach Ranger".
GymGen uses: **League/level card** (level badge, visits · points · badges, bar to next level, "3 more visits to reach Gold"); the streak widget gets a character/mascot half in Green style; the owner gets a "Members by level" bar.
