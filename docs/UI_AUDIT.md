# GymGen member UI audit

Checked against `docs/DESIGN_LANGUAGE.md` (DL). Measurements are in logical dp, from the goldens (360 x 800, 2x) and the code. Rule ids: DL section number.

Screens checked: Home (`member_0_*`, `home_workout`, `home_people`), Train (`member_1_*`), Shop (`member_2_*`), You (`member_3_*`, `badges`, `plans`), Settings, Notifications, People (`mates`), Instants, Join, Sign in, Person.

Note: in the goldens, every soft shadow (`softShadow`, `AppButton` glow, nav bar) draws as a hard grey ledge under the element. The test renderer may not blur shadows, so check this on a device first. If it shows there too, drop the 8 dp y-offset (common.dart:275).

---

## Root cause in one line

There is no token layer. `pad` (20) is the only shared value. Everything else is a literal: **17 different radii**, **~30 font sizes including 6 fractional ones**, and 4 different side insets (12, 20, 26, 36). Most defects below come from that. Fix 1 (tokens) first, then work down the table.

---

## Ranked defects

| # | Sev | Screen | What is wrong | Rule | File:line | Fix |
|---|---|---|---|---|---|---|
| 1 | High | All | No spacing/radius/type tokens; literals everywhere (radii 2,3,4,5,6,8,13,14,15,16,17,18,22,26,28,30,99; sizes 8.5,11.5,12.5,13.5,14.5,16.5…) | DL 2-5 | common.dart:11 (only `pad`) | Add `abstract class S {edge=20, gutter=12, section=32, card=16, hero=20}`, `R {xs=4,s=8,m=12,l=16,xl=24,xxl=28,full=999}` and fixed `T` sizes 84/34/28/20/16/14/13/12 in `app_theme.dart`. Replace literals screen by screen. |
| 2 | High | Home | Deck cards sit at x=26..334 while the crew list, header and dots use 20..340. Edges don't line up: this is the "padded inward" feeling | DL 2 carousel | today.dart:41 (`viewportFraction: 0.93`), today.dart:99 (`20 - Deck.gap - 6` = 8), deck.dart:19 (`gap = 6`), deck.dart:53 | Make the active card span exactly 20..340: drop the outer `Padding` (today.dart:99), use `PageView(padEnds: false)` with `viewportFraction = (W - 40 + 12) / W` and per-page `Padding(left: 20, right: 0)` for page 0 with a 12 gutter, or simpler: `ListView` + `PageScrollPhysics`, `itemExtent: W - 40 + 12`, `padding: EdgeInsets.only(left: 20, right: 8)`. Card width = W - 40 = 320. |
| 3 | High | Home | After a swipe, the workout card snapped to x=46..352: off-centre and clipped by the screen edge (`home_workout.png`) | DL 2 | test/screens_test.dart:119-121 drag, deck.dart:50 | Partly the shot being taken mid-settle (pump 1 s after a 320 px drag). Fix #2 removes the asymmetry; also `pumpAndSettle` before `shot`. |
| 4 | High | Sheets: Change plan | Tapping a plan **commits it immediately** (fee changes) with no confirm, no toast, and no "current" marker | DL 1.5, 8 sheet | you.dart:292 (`onChanged: s.setPlan`) | Keep the selection in local state. Mark the current plan with a "Current" tag. Add a primary `AppButton('Switch to Yearly · ₹11,000')` that calls `setPlan`, then `s.say('Plan changes on 7 Dec')`. |
| 5 | High | You | "Join league" is styled as a 4th stat tile. One tap joins with no explanation or confirm, and the label overflows its tile (text runs to x=334 in a tile ending at 340) | DL 11, 7 | you.dart:76-78, you.dart:143 (`FittedBox`) | Remove it from the stats row (3 stats only). Move the league to its own row: `Line(lead: IconTile(trophy), title: 'Gym league', sub: 'Ranked on your own goal', trail: AppButton('Join', small))` with a toast. |
| 6 | High | Many | Explanatory paragraphs: "Swipe right to mark read, left to archive", "Sample products for the demo…", "Ask the front desk…", "You pay at the gym or by UPI…", "Start with something you can do in a bad week…", "Use the number you joined with…", demo numbers, sheet intros | DL 10 | notifications.dart:36; shop.dart:56; auth.dart:121, 163, 166, 373, 386; you.dart:22, 34, 205; crew.dart:301, 546, 558; instants.dart:446, 460 | Delete them. Keep at most one helper line next to a field (`helperText`). Move every demo disclaimer into one "About this demo" row in Settings. Swipe hints: drop the hint, keep swipe and add a long-press menu. |
| 7 | High | Home | "Your crew" toggle: two 36x30 icon-only segments (moon / runner). Their meaning is unclear and they are under 48 dp. Long-press to pick a time can't be discovered | DL 7, 8 toggles | people.dart:104-105, 118; people.dart:99 (`onLongPress`) | Use `Segments` with text: `[Rest] [Coming]` at 48 high, `R.full`. After "Coming", show a "6:30 PM ▾" chip that opens the time picker, and drop the long-press. |
| 8 | High | Notifications | Archive by swipe gives a toast with no Undo | DL 8 toast | notifications.dart:160-163; app_state.dart:118 (`say(String)` has no action) | Extend `say(text, {String? action, VoidCallback? onAction})`; use `say('Archived', action: 'Undo', onAction: () => s.unarchive(n))`. |
| 9 | Med | All tabs | Floating nav bar inset 12 from screen sides, content at 20. Content hard-cuts at the nav top (opaque `ColoredBox(c.bg)`); half-rows show under it | DL 8 nav | shell.dart:78-81 | `margin: EdgeInsets.fromLTRB(20, 0, 20, bottom + 12)`. Replace the opaque `ColoredBox` with a 24 dp `bg` gradient fade above the bar, and give the scroll view `padding.bottom: 96`. |
| 10 | Med | All | Radii disagree between siblings: Panel 22, hero 28, workout art 28, Train cards 20 (`Art` default), product tiles 18, notification swipe bg 22, sheet 26, nav 28, icon tiles 13/14, RoundIcon 15 vs Deck RoundIcon 16, ThemePicker 18/15 | DL 4 | common.dart:263, 268, 285, 483, 528, 611; deck.dart:177; today.dart:127; shop.dart:99, 111; you.dart:386, 400; notifications.dart:134 | Cards/hero/art → 24; sheet + nav → 28; buttons, inputs, tiles, segments → 16; icon tiles/avatars → 12. Inner segment = 16 - 3 = 13 → use 12. |
| 11 | Med | All | Section titles use 5 sizes: `Head` 19, "Your crew" 21, calendar month 18, "Badges" 15, SubPage title 22 | DL 5, 8 Head | common.dart:369; people.dart:52; you.dart:621, 471; common.dart:505 | All section titles = `Head` at `h2` 20. Head padding `top: 32, bottom: 12` (now 26/8, common.dart:365). Calendar month = `title` 16 inside its card. |
| 12 | Med | Notifications | Text column x differs per card: 72 (fee), 92 (request), 88 (news). The fee card has a bare icon, the others a 40 dp tile. "Pay" is a text button here and a filled button on You | DL 8 row | notifications.dart:49-57, 182-190 | Every card: 40 dp lead tile (`R.m`) + 12 gap → text at card+68. Fee card: `IconTile(Icons.event)` and the same `AppButton('Pay', small)` as You. |
| 13 | Med | Notifications | Unread dot is hard-coded red `0xFFE5321B`; red is reserved for errors. Unread title also jumps 15.5 → 16.5 (layout shift) | DL 6, 5 | notifications.dart:203, 197 | Dot = `c.accent` 8 dp. Title fixed 16, unread = weight 800 vs read 600. |
| 14 | Med | People, Home | Avatars without a ring are inset ~4-6 dp (transparent 2.5 border + 1.5 pad), so faces in one list don't share a keyline (`mates.png` avatar at x=26 vs search at 20) | DL 2 keylines | deck.dart:115-124 (`Ringed`) | Always reserve the ring outside the keyline: wrap so the *ring box* starts at 20, or when `ring == null` use `c.line` as the ring colour so every row looks the same. |
| 15 | Med | You, Badges | Badge progress bars change width with the "42/50" text width (end at 298 vs 312) | DL 2 alignment | you.dart:505, 512 | Put the count above the bar on the title row (`Row(title, Spacer, count)`), bar full width below. |
| 16 | Med | Join | Phone shows "Enter a 10-digit mobile number" while the field holds a valid 10-digit number (`join.png`). The error is red but the border stays green | DL 1.5, 6 | auth.dart:149-157; app_theme.dart:109-110 (`errorBorder: accent`) | Check on a device that the stale error clears on change (`autovalidateMode` is set at auth.dart:106; the error survives `enterText` in the test). Set `errorBorder`/`focusedErrorBorder` to `p.bad`. |
| 17 | Med | Inputs | Input border `line` (ink 14%) is 1.32:1 on white. Fields are nearly invisible | DL 6 (WCAG 1.4.11 3:1) | app_theme.dart:34, 106 | Add `outline = ink.withValues(alpha: 0.38)` (about 3.1:1) for input and outline borders; keep `line` for dividers. |
| 18 | Med | Home header | Overlapping "AD ST" avatar stack beside the bell has no label; "ST" is clipped by "AD" | DL 1.4, 10 | today.dart:88; instants.dart:535-541 | Replace with a single 48 dp `RoundIcon(Icons.photo_camera_outlined, badge: count)` labelled "Instants", or put the story row under the header permanently like Instagram. |
| 19 | Med | Train | Header chip shows "AR" (the trainer) with a lime ring and no label. It reads as the user's own avatar | DL 1.4 | train.dart:72, 471-490 | Label it: `Tag('Coach Anita')` + avatar 32, or move it into a "Your coach" row on Train. |
| 20 | Med | Home, You | Hard-coded colours outside the Palette: rest blue `0xFF5B8FB0`, stat greens/blues/amber `0xFF2E961A`, `0xFF3F7EC9`, `0xFFE0A100`, archive grey `0xFF6B6F68` | DL 6 | people.dart:118; you.dart:70-78; notifications.dart:157 | Add `info`/`infoBg` to `Palette`; map streak → warm, visits → good, perfect → info. |
| 21 | Med | You, Home | Amber/ember icons on white tiles are 1.6:1 (flame, star). They fail 3:1 non-text contrast in light mode | DL 6 | you.dart:68, 110 (`ember`, `Medal.tone`) | In light mode use `c.warm` (85500A, 5.8:1) for icons; keep `ember` only on dark/green grounds. |
| 22 | Med | Home streak card | "week streak" is in a `FittedBox(scaleDown)`, so it gets *smaller* when text scale goes up (`member_0_dark`, 1.5x: about 9 dp) | DL 5 | today.dart:220-223 | Remove the `FittedBox`. Put "week streak" on its own line under the number at `title` 16. |
| 23 | Low | Header | Script name gets an extra ~7 dp left inset vs the overline (ScriptName left pad 2 + Yellowtail side bearing); "Hi" to "Dev" gap ~16 dp | DL 8 header | common.dart:305, 431 | `ScriptName` padding `left: 0`, and `Transform.translate(Offset(-3, 0))` for the glyph bearing. Gap after "Hi" = 6. |
| 24 | Low | Touch targets | RoundIcon 46, Goal pill ~34 tall, BadgeShelf row ~42, calendar chevrons fine (48) | DL 7 | common.dart:483; you.dart:174, 468 | RoundIcon `fixedSize: Size(48, 48)`. Goal pill `minHeight: 40` + 4 dp hit slop. BadgeShelf `vertical: 10`. |
| 25 | Low | Shop | "Load more (6 in total)" under a horizontal carousel turns it into a grid. Two browse modes for one row | DL 8 carousel | shop.dart:75-77 | Replace with a `Head('Gym wear', action: 'See all')` that pushes a grid page; the carousel stays a carousel. |
| 26 | Low | Settings | Theme picker is icon-only (sun/moon/"A"). Trailing chevrons end at 332, the segment ends at 340 | DL 8 toggles, 2 | you.dart:377-405; common.dart:233 | Labels "Light / Dark / Auto" in `Segments`. Pad trailing chevron so its glyph edge sits on 340 (`Transform.translate(Offset(6,0))` or `trail` with `-6` margin). |
| 27 | Low | Badges sheet | Locked badge shows a padlock instead of its own icon at low opacity; bar colours vary (amber/grey/green) with no legend | DL 6 | you.dart:550-566, 505 | Locked = own icon at 40% + `surface` tile. Bar colour = `c.good` always. |
| 28 | Low | Line rows | Two-line rows with 9 dp vertical padding give 54-60 dp rows of uneven height | DL 7 | common.dart:219-220 | `minHeight: 64` when `sub != null`, else 56; vertical padding 10. |
| 29 | Low | Motion | Many different durations (180, 200, 220, 260, 400, 500 ms) | DL 9 | common.dart:163; today.dart:93; crew.dart:168; shell.dart:94 | 150 for toggles, 220 for size/cards, 300 for progress fills. One constant set in `app_theme.dart`. |

---

## You page

### What is wrong now (`member_3_light.png`)

- **The calendar takes 63% of the first screen** (y 98-508 of 800) to show 1 visit. A month grid mostly shows empty days. The things a member checks most (streak, next payment) are below the fold or squeezed.
- **Header is just a name.** There's no avatar and no identity row; the gym name is an overline. The settings gear is the only action.
- **Stat row mixes stats and a CTA** ("Join league"), uses 4 different tint colours (rainbow), and labels are vague ("perfect").
- **Badges** sit in a cramped 42 dp row with 30 dp medals and an "x/y" counter. Hard to read and under 48 dp.
- **Membership** card has the `left: 58` hack for its links (you.dart:277), so the links don't align with anything. "Change plan" and "Receipts" are two different link colours.
- **Legend** ("Visit", "Week in your streak") explains the calendar. With a better visual you wouldn't need it.
- Everything is the same white card weight, so nothing leads.

### Proposed layout (top to bottom, all on the 20 keyline)

```
┌ 20 ─────────────────────────────── 340 ┐
│ [Avatar 56]  Dev Menon (script 34)   [⚙48]│  identity row; overline "Ironyard Fitness · Member since Mar"
│                                          │  16
│ ┌ Hero (r24, pad 20, green field) ─────┐ │
│ │ 🔥 11  week streak        ❄ 2 freezes │ │  number 84 → 56 here; one hero per screen
│ │ This week  ● ● ○ ○   2 of 4          │ │  4 goal dots (not 7 days), 13 small
│ │ Goal 4/week ✎                         │ │  48-high pill, opens goal sheet
│ └──────────────────────────────────────┘ │
│                                          │  12
│ [ 42 visits ] [ 10 perfect weeks ] [ 18 best ] │ 3 equal tiles, r16, surface fill, number 20 / label 12, one colour
│                                          │  32
│ Activity                        Dec ‹ › │  Head 20
│ ┌ card r24 pad 16 ─────────────────────┐ │
│ │ 12-week heatmap: 12 cols x 7 rows,    │ │  replaces month grid; ~120 high
│ │ 14 dp cells r4, good / goodBg / surface│ │  tap → full month calendar page
│ └──────────────────────────────────────┘ │
│                                          │  32
│ Badges                       See all 5/6 › │ Head 20 with action
│ [ 56 medal ][ 56 ][ 56 ][ 56 ][ 56 ] →    │  horizontal carousel, label 12 under each
│                                          │  32
│ Membership                                │  Head 20
│ ┌ card ────────────────────────────────┐ │
│ │ [tile40] Monthly · ₹1,200            │ │
│ │          Due in 4 days (warm)  [Pay] │ │  AppButton small primary
│ │ ─────────────────────────────────── │ │  divider at text keyline (card+68)
│ │ Change plan                        › │ │  Line rows, 56 high
│ │ Receipts                           › │ │
│ └──────────────────────────────────────┘ │
│                                          │  32
│ Gym league                               │  Head 20
│ [trophy tile] Ranked on your own goal [Join] │ Line row; once joined shows "3rd · 92%" + ›
└──────────────────────────────────────────┘
                                             96 bottom clearance
```

### Values

| Element | Value |
|---|---|
| Identity row | Avatar 56 (existing `size * 0.32` radius), 12 gap, script 34, gear `RoundIcon` 48 on x=292..340 |
| Hero | `Hero2`, radius 24 (was 28), padding 20, height ~180 |
| Stat tiles | 3 x `Expanded`, gap 12, height 72, `R.l` 16, `surface` fill, number `T.number(size: 22)`, label `label` 12, no `FittedBox` |
| Heatmap | 12 weeks, cell 14, gap 4, radius 4; colours `surface` (none) / `goodBg` (week in streak) / `good` (visit). Today outlined in ink 1.5 |
| Badges | `Carousel(width: 72)`; medal 56, label 12 under, locked = own icon 40% |
| Membership | Single `Panel`; links become `Line` rows (removes you.dart:277 `left: 58`) |
| Section gaps | `Head` 32 above / 12 below |

### Code touch points

- you.dart:47-92 (`YouTab.build`): reorder to identity → hero → stats → activity → badges → membership → league.
- you.dart:59-64: move `VisitCalendar` to a pushed "Activity" page; add a compact `VisitHeatmap`.
- you.dart:66-80: 3 stats, remove league tile.
- you.dart:454-476 (`BadgeShelf`): becomes a `Head` + `Carousel`.
- you.dart:232-285 (`MembershipCard`): links → `Line` rows; remove `left: 58`.
- common.dart:391-447 (`TabPage`): add an optional `lead` widget (avatar) before the title.
