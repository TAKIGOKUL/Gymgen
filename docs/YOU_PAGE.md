# The You page: complete reference

The You page is the 4th tab for members and trainers. Owners use "More" instead.
Code: `lib/features/member/you.dart`; the Climb card is in `lib/features/member/home_extras.dart`.

---

## 1. Bottom tab bar

- **Four tabs.**
  - Member: Home · Train · Shop · You.
  - Trainer: Home · Clients · Shop · You.
- **Look.** A floating bar at the bottom. The active tab is highlighted in lime (`#66E048`).
- **Badges on tabs.** A dot shows on Crew/Clients when there are unread chats, and on People when join requests are waiting.
- **Tapping a tab:**
  1. closes any open keyboard;
  2. switches the page (with a page transition);
  3. on You, replays the streak flame and count-up animation.
- **Holding Train** (members, 500 ms) opens Train with search already open.
- **Full screen.** The app runs in immersive mode, so Android's status bar and navigation bar stay hidden. Swiping from the edge shows them briefly, and the mode comes back when you return to the app.

## 2. Top bar (fixed, does not scroll)

| Button | Where | What it does |
|---|---|---|
| ⌚ **Watch** | left | **First tap:** asks which watch/fitness app you use, once. **After that:** opens that app. **Long press:** change the app. The choice shows under Settings › Linked apps. |
| 📊 **League** (podium icon) | left | Opens the **League page**: your league's table (people at your level in your gym, ranked by points), then the **Weekly challenge** card. |
| ⚙️ **Settings** | right | Opens Settings (section 6). |

## 3. Pinned header (fixed, under the top bar). Not a card.

- **Photo** (54 px, lime ring, camera badge).
  - Tap: take a new face photo. It is saved to your profile and synced.
- **Name.**
- **Line under the name:** gym name · masked phone (•••• last 4) · plan (members only; for trainers it reads "Trainer at <gym>").
- **Streak pill** (amber outline).
  - Shows an animated flame, the number of weeks, and "wk".
  - The number counts up from 10 below each time you open the tab.
  - **Logic:** a week counts when your visits reach your weekly goal. Freezes can save a missed week.
- A hairline under the header.
- **This week bar** (uppercase "THIS WEEK 2/4", with a blue "❄ N freezes" chip on the right):
  - "This week done/goal";
  - ❄ N if you have saved streak freezes (tooltip explains);
  - one segment per planned visit, lit lime as you check in.

## 4. Scrolling content, top to bottom

### 4.0 Conditional cards (only when they apply)
- **Comeback card** (soft green panel). Appears after a break.
  - Shows a title and a message.
  - **Take an easy week** button: lowers this week's goal so the streak survives.
- **New badge card** (MilestoneCard). Appears in the week you reach a badge tier.
  - Shows a medal, "New badge this week", the badge name and what it counts.
  - **Share with circles** posts the badge to your crews, where buddies can cheer.
  - **Not now / Nice** keeps it private and hides the card.

### 4.1 Climb card (members only). The page's one green **card**.
Tapping anywhere on it opens the League page.

- **Ring:** % progress to the next level, with "LEVEL n" inside. It animates on open.
- **YOUR CLIMB:** level name, points / next threshold, and "N to <next level>" (at the top level: "Hold the crown").
- **#rank of N:** your place in your league (same level, same gym).
- **Ladder:** the 6 levels, Rookie · Sprinter · Veteran · Pro · Elite · Beast. Levels you've reached are lit.
- **Number strip:**
  - Week pts;
  - Sessions x/10 (sessions counted toward points this week);
  - Boost (the streak bonus %, which grows with your streak);
  - Kudos (received this week).
- **Footer:**
  - minimum moves per session for your level;
  - your most-trained muscle this week;
  - the date the next level opens (when time is the blocker).

**Level logic (`lib/logic/levels.dart`):**
- **Points** come from logged sets. They are boosted by your streak and capped per week, so binge sessions don't jump levels.
- **Each level needs** a points threshold, a minimum number of weeks, and a minimum number of moves per session.
- **Workouts and programs change with the level.** Train offers only your level's workouts, with that level's sets, reps and rest (60–120 s).
- **Alerts** (for example, points stopped while membership is paused) appear in the League page.

### 4.2 Overview. Header "Overview" plus one **panel**: a number strip split by hairlines.
| Number | Meaning | Tap |
|---|---|---|
| Check-ins | Distinct days you checked in, all time | — |
| Best streak | Longest week streak ever | — |
| Badges | Badge tiers earned | Opens all badges |
| Buddies | Accepted gym buddies | — |

### 4.3 Activity deck. Two **cards**: swipe between them, or use the **Activity | Muscles** switch next to the header. Dots underneath show which one is showing.
1. **Activity card**
   - **Goal button** (green chip, "Goal n/week ✎"). Opens a picker for your weekly goal, limited by the gym's open days. The change starts next Monday; it shows "· m next" until then, or "Paused" while membership is paused.
   - **Heat map | Calendar switch** (pill control, top right of the card). Switches the view and remembers your choice.
   - **Calendar view:**
     - a month grid with ‹ › to change months;
     - visit days are filled lime;
     - days inside a streak week are tinted;
     - today is ringed;
     - future days are outlined;
     - legend: Visit · Week in your streak.
   - **Heat map view** (see 4.3a).
2. **Muscles card**
   - A body map coloured by how recently each muscle was trained:
     - strong green: within 1 day;
     - medium: 2–3 days;
     - light: 4–6 days;
     - grey: 7+ days or never.
   - A legend sits under it.

#### 4.3a Heat map
- Shows **6 weeks** at a time as a 7-day × 6-week grid (Mon–Sun columns).
- The title reads "Last 6 weeks · N", or "<from> to <to> · N" when you page back. N is the number of visits in that range.
- **‹ Earlier weeks / Later weeks ›** pages through history, 6 weeks at a time.
- **Each square:**
  - lime gradient: a day you checked in;
  - tinted green: a day inside a streak week;
  - plain: no visit;
  - outlined: future days;
  - ringed: today.
- It uses the same visit data as check-ins (`person.visits`, one per day), synced from the cloud.
- Screen readers hear "N visits from <date> to <date>".

### 4.4 Training. Header "Training" plus one **panel**.
- **Number strip:** sets this week · reps this week · change in sets vs last week (+ green, − amber).
- **TOP MOVES · LAST 30 DAYS:** numbered 1–5, each showing the exercise, its muscle, the number of sets, and a lime bar relative to your most-done move.

### 4.5 Badges. Header "Badges" with an **All** link.
- A full-width shelf of round badge medals (number and what it counts, e.g. WEEKS, VISITS), each with "Tier n" under it. Scrolls sideways.
- **All** opens every badge with its tiers.
- Badge tones go from tier 1 to tier 4 (bronze to top).

### 4.6 Log out
- An outlined full-width button at the very bottom. It signs you out of this phone. Cloud data stays.

## 5. Things that used to be on the You page (removed or moved)

| Item | Status |
|---|---|
| Big green streak hero (64 px photo, 72 px streak number) | Replaced by the slim pinned header |
| Level strip inside the hero (level, #rank, pts bar) | Merged into the Climb card |
| Separate LevelCard / LeaguePreview / "Rookie league" table card | Removed; the table lives on the League page |
| 4 separate stat tiles (Check-ins, Best streak, Badges, Buddies) | Now one Overview strip |
| Progress card 3×2 grid (sets/reps vs last week) | Sets and reps moved to Training; the rest is in the Climb strip |
| Weekly challenge | Moved to the League page |
| Log out icon in the top bar | Moved to the bottom button |
| Badges row in Settings › Linked apps | Moved onto the page (4.5) |
| "Experience" level picker / set level | Removed: levels are earned with points only |

## 6. Settings (gear icon)

1. **Account card** (photo, name, gym). Opens **Account**:
   - sign-in number;
   - Update profile photo;
   - Show initials instead of photo;
   - Delete account (asks to confirm).
2. **Plan › Membership** (members). Opens the Membership page:
   - your plan, fee and next payment;
   - **Stop membership:** asks to confirm and shows the end date. The rule is that you must give notice 5 days before the payment date, otherwise it ends the following cycle. After stopping it shows "Ends on <date>" with an **Undo** button. The owner gets a notice and sees "leaving <date>".
3. **My days** (trainers): the days you work, which members see.
4. **App:**
   - **Notifications:** reminders and alerts on/off;
   - **Linked apps:** watch/fitness app and music app, each with **Delink**;
   - **Privacy:** what your gym and friends see, the Instants rule (gym only, 48 h), buddy chats; what you agreed to; Blocked people (Unblock); Download my data; Delete my account.
5. **Display:**
   - **Theme:** System / Light / Dark;
   - **Matte background:** a grain texture switch.
6. **GymGen plan** (owners only).
7. **Log out.**

## 7. Colour palette (`lib/theme/app_theme.dart`)

**Green scale (`G`):**

| Name | Hex | Name | Hex |
|---|---|---|---|
| abyss | `#060906` | primary | `#4CAE38` |
| night (dark bg) | `#080D09` | **signature (lime)** | `#66E048` |
| deep | `#131B14` | bright | `#91E97B` |
| moss | `#1E291F` | pale | `#BFF2B2` |
| base (hero green) | `#0E3A12` | mist | `#EAFBE5` |
| leaf | `#2C6B20` | forest | `#22601F` |
| fill | `#367C28` | | |

**Accents:**

| Name | Hex | Used for |
|---|---|---|
| cream | `#EEF6EA` | Text on green cards |
| ember | `#FFC15A` | Flame, streak pill |
| coral | `#FF7A63` | Down trends |
| heart | `#FF5A6E` | Kudos/likes |
| ice | `#8DBFD6` | Freezes |

**Light theme:**

| Role | Hex |
|---|---|
| bg | `#D6F7E8` |
| surface | `#DFF2EA` |
| ink | `#174D38` |
| accent / good | `#2E7D5B` |
| warm | `#B45309` (on `#FEF3C7`) |
| bad | `#B91C1C` (on `#FEE2E2`) |

Cards in light mode are a white → `#EFFBF5` gradient with a soft shadow.

**Dark theme:**
- bg: night `#080D09`;
- cards: deep/moss;
- bad: `#FFA996` on `#4A1D15`;
- warm background: `#3A2C12`.

Lime tiles get a deep-green border in light mode and a lime border in dark mode, so the edge stays visible.
