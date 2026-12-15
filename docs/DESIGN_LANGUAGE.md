# GymGen design language (member app)

One page of rules. If a value is not listed here, it is wrong. Tokens map to `lib/widgets/common.dart` and `lib/theme/app_theme.dart`.

**Data rule:** every build saves to the cloud (`API_URL` is required). There is no demo or local-only build.

---

## 1. Principles

1. **One left edge.** Every screen has one content keyline at **20 dp** from each side. Headers, cards, carousel first items, list avatars, section titles and the nav bar all start on it.
2. **Values come from scales.** Spacing, radius, type size and colour each come from a short fixed list. Fractional sizes (12.5, 13.5, 16.5) and one-off radii (13, 15, 17) are not allowed.
3. **One hero per screen.** One display number or headline card is the loudest thing. Everything else steps down.
4. **The UI explains itself.** Labels, icons and states carry the meaning. No paragraph under a heading tells the user how the screen works.
5. **Every tap answers.** A tap changes something visible within 100 ms: a state, a sheet, a page or a toast. Undo-able actions show Undo.
6. **Quiet motion.** Movement shows cause and effect. It never decorates.

---

## 2. Layout

| Token | Value | Use |
|---|---|---|
| `edge` | **20** | Screen side margin, everywhere. `pad = EdgeInsets.symmetric(horizontal: 20)` |
| `gutter` | 12 | Gap between side-by-side cards, carousel items, stat tiles |
| `section` | 32 | Space above a section title (`Head`) |
| `headBelow` | 12 | Space between a section title and its content |
| `stack` | 12 | Gap between stacked cards in a list |
| `cardPad` | 16 | Inner padding of every card (`Panel`) |
| `heroPad` | 20 | Inner padding of hero cards (streak card, workout card) |
| `bottomClear` | 96 | Bottom padding of scroll views above the floating nav |

**Keylines (from left):** `20` content start; `20 + 40 + 12 = 72` text start in rows with a 40 dp lead (avatar or icon tile). Inside a card: `20 + 16 = 36` content start; `36 + 40 + 12 = 88` text start.

**Carousels and decks:**
- Item 1 starts on the 20 dp keyline. Items are separated by `gutter` (12). The last item ends 20 dp from the right edge when scrolled to the end.
- A paging deck (Home) shows the active card **exactly 20..W-20** with the neighbour peeking **8 dp** beyond the right margin. In Flutter: `PageView` with `padEnds: false` and a `viewportFraction` such that `cardWidth = W - 40` and peek comes from the gutter, or a `ListView` with `PageScrollPhysics` and item extent `W - 40 + 12`. Never centre a card with symmetric inner padding that differs from 20.
- Full-width rows below a deck use the same 20 keyline, so card edges and list edges line up.

**Grid:** all spacing is a multiple of 4. Layout-level gaps are multiples of 8 where possible.

---

## 3. Spacing scale

`4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48`

- 4: icon to its label, title to subtitle.
- 8: chip to chip, button icon to text.
- 12: row items, stacked cards, gutters.
- 16: card padding.
- 20: screen edge, hero padding.
- 24/32: between sections.
- 40/48: empty-state breathing room.

---

## 4. Shape (corner radius)

| Token | Radius | Use |
|---|---|---|
| `r.xs` | 4 | Progress bars, tiny indicators |
| `r.s` | 8 | Small tags inside cards, text-button ink |
| `r.m` | 12 | Icon tiles (40 dp), avatars (40 dp), calendar day cells |
| `r.l` | 16 | Buttons, inputs, segmented controls, product image tiles, toasts, stat tiles |
| `r.xl` | 24 | Cards (`Panel`), hero cards, carousel cards |
| `r.xxl` | 28 | Bottom-sheet top corners, floating nav bar |
| `r.full` | 999 | Chips, pills, dots, toggles |

**Nesting rule:** inner radius = outer radius - padding (24 outer, 16 padding -> 8 inner; 24 outer, 8 padding -> 16 inner). An inner element never has a larger radius than its container.

---

## 5. Type scale (Archivo, Yellowtail for names only)

| Role | Size / line | Weight | Use |
|---|---|---|---|
| `number` | 84 / 0.98 | 900, wide | The one hero number (streak). Max one per screen |
| `display` | 34 / 1.05 | 900 | Title on art cards (workout) |
| `h1` | 28 / 1.1 | 900 | Tab and page titles |
| `h2` | 20 / 1.15 | 900 | Section titles (`Head`), sheet titles |
| `title` | 16 / 1.25 | 800 | Row titles, card titles, button labels |
| `body` | 14 / 1.45 | 500 | Body, subtitles, values |
| `small` | 13 / 1.35 | 500 | Metadata, timestamps, helper |
| `label` | 12 / 1.2 | 700 | Nav labels, badges, weekday letters |
| `script` | 38 | Yellowtail | The member's name, once, in the header |

Rules: 8 sizes only. Nothing under 12. Never change font size to show state (unread etc.). Use weight or a dot. Do not use `FittedBox(scaleDown)` on text that the user's text scale should grow; give it room or let it wrap.

---

## 6. Colour roles

Taken from `Palette`. Hard-coded hex in feature code is not allowed.

| Role | Light | Dark | Meaning |
|---|---|---|---|
| `bg` | F4F6F1 | 08130B | Screen ground |
| `card` | FFFFFF | 12251A | Cards, sheets, nav |
| `surface` | E6ECE1 | 1C3526 | Tiles, chips, secondary buttons |
| `ink` | 12251A | EEF6EA | Primary text and icons |
| `muted` | ink 66% | ink 66% | Secondary text (5.0:1 on bg, passes AA) |
| `accent/good` | 1C7012 | A8F29A | Primary action, success, in-gym |
| `warm` | 85500A | FFC15A | Streak, due soon, coming later |
| `bad` | A8200D | FFA996 | Errors and overdue only |
| `info` (add) | 3F6E91 | 9CC6E6 | Rest day, neutral info, "perfect week" |
| `line` (fix) | ink 38% | ink 40% | Input and outline borders (must reach 3:1) |

- Text contrast >= 4.5:1; large text (>= 18 bold) and icons/borders >= 3:1 (WCAG 1.4.3, 1.4.11).
- Red is never decoration: unread dots use `accent`, not red.
- A status uses the same colour everywhere (In gym = good, Coming later = warm, Rest = info).
- Tints for tiles: `role` at 12% over `card`. One tint family per row; do not rainbow neighbouring tiles.

---

## 7. Touch targets and density

- Minimum tap target **48 x 48 dp** (visual can be smaller; pad the hit area). 8 dp between targets.
- Icon buttons in headers: 48 dp square, `r.l`, `surface` fill.
- Rows: min height 56 (one line) / 64 (two lines).
- Segmented controls: each segment >= 48 x 40 with a text label or a tooltip plus a visible selected state.

---

## 8. Components

**Header (`TabPage`)**: overline (13, accent) + `h1` 28 on the 20 keyline; actions are 48 dp `RoundIcon`s, right edge on `W - 20`. 16 below the header before content. Script name sits on the same left keyline (no extra left inset).

**Section title (`Head`)**: `h2` 20, 32 above, 12 below. Optional action is a text button aligned to the right keyline. All sections on a screen use `Head`; do not hand-roll titles with other sizes.

**Card (`Panel`)**: `card` fill, `r.xl` 24, padding 16, soft shadow in light mode only, no border. Tappable cards show ink ripple and either a chevron or an obvious action. Cards in a list: 12 apart.

**Hero card**: `r.xl` 24, padding 20, edge-to-edge between the 20 keylines. One per screen.

**List row (`Line`)**: lead 40 dp (`r.m`), 12 gap, title `title`/16, sub `small`/13, trail right-aligned on the keyline. Chevron only when the row navigates.

**Carousel**: see Layout. Item radius `r.xl` 24 (art cards) or `r.l` 16 (product tiles). Paging decks show dots 8 dp high, 12 below the deck.

**Buttons**: primary (lime gradient, 56 high, `r.l`), secondary (`surface`, 48 high), text button (accent, 48 hit area). One primary per screen region. Button labels are verbs: "Check in", "Pay Rs1,200".

**Toggles/segments**: one component (`Segments`) for all choices of 2-4 options. Icons-only segments must carry a label under or beside them, or be replaced by text.

**Chips/tags**: `r.full`, 12/700 label, `surface` or role tint.

**Bottom sheet**: top radius 28, padding 20, drag handle 40 x 4, title `h2` 20. A sheet that changes data ends with one primary button; nothing is committed by tapping an option alone.

**Toast**: bottom, 16 radius, max one line, verb in the past tense, and **Undo** for destructive or reversible actions.

**Nav bar**: floating pill, margin 20 sides (same keyline as content), `r.xxl` 28, items 48+ high, selected = `goodBg` pill + `good` icon/label. Content scrolls under a 24 dp fade, not a hard cut.

**Empty state**: icon 40, title 16, one short line, one action.

---

## 9. Motion

- Durations: 150 ms (state change, toggles), 220 ms (cards, sheets), 300 ms max (page transitions). Curve `easeOutCubic` in, `easeInCubic` out.
- Animate one property per change. Do not animate size and colour and position at once.
- No idle or looping animation except an active timer.
- Honour `MediaQuery.disableAnimations`.

---

## 10. Writing

- Titles: 1-3 words. Buttons: verb + object.
- No explanatory paragraphs under titles. If a screen needs one, the design is wrong; fix the label, the icon or the empty state.
- Helper text: max one line, only next to the field it helps.
- Demo disclaimers live in one place (Settings > About demo), not on every screen.
- Numbers carry units next to them ("11 weeks", "42 visits"), not in a separate caption.

---

## 11. Do / Don't

| Do | Don't |
|---|---|
| Start every card, list and carousel on x = 20 | Inset a hero card to 26 while the list below is at 20 |
| Use radius 4/8/12/16/24/28/full | Use 13, 14, 15, 17, 18, 22, 26, 30 |
| Use the 8 type sizes | Use 11.5, 12.5, 13.5, 14.5, 16.5 |
| Use `Head` for every section | Mix 15, 18, 19, 21 dp section titles |
| Show selected state and label on icon toggles | Moon/runner icons with no words |
| Commit with an explicit button in sheets | Change the plan the moment an option is tapped |
| Toast + Undo after archive/remove | Archive silently with no way back |
| Accent dot for unread | Red dot for unread |
| 48 dp hit areas | 30 dp toggle segments, 34 dp goal pill |
| A stat tile shows a stat | A stat tile that is secretly a "Join" button |

---

## 12. Patterns from well-regarded apps

- **Instagram**: header actions and avatars share the screen keyline; story rings are the only decoration on avatars; profile = identity row, 3 stats in one row with number over label, then content grid.
- **Telegram**: settings rows with 40 dp coloured icon tiles on one keyline, text column aligned across all rows, one-line subtitles, no paragraphs.
- **Duolingo**: tiered header sizes per tab but titles always in the same position; streak is the one hero number; art in every header is avoided when it carries no information ([Duolingo blog](https://blog.duolingo.com/core-tabs-redesign)).
- **Strava**: profile leads with identity, then a compact stats block and a weekly activity chart; detailed history is one tap away, not on the profile ([Strava support](https://support.strava.com/hc/en-us/articles/216917697-Your-Strava-Profile-Page)).

---

## Sources

- Android, content structure (16 dp compact margin, margins scale with width): https://developer.android.com/design/ui/mobile/guides/layout-and-content/content-structure
- Material, spacing methods (8 dp / 4 dp increments, keylines): https://material.io/design/layout/spacing-methods.html
- Material 1, metrics and keylines (screen edge 16 dp, 8 dp grid): https://m1.material.io/layout/metrics-keylines.html
- Android accessibility (48 x 48 dp targets, 8 dp apart; 4.5:1 text; 3:1 non-text): https://developer.android.com/design/ui/mobile/guides/foundations/accessibility
- Google, touch target size: https://support.google.com/accessibility/android/answer/7101858
- Apple design tips (44 x 44 pt minimum hit target): https://developer.apple.com/design/tips
- Apple HIG, layout (system margins, readable width): https://developer.apple.com/design/human-interface-guidelines/layout
- Compose Material 3 shapes (xs..xl corner scale): https://developer.android.com/reference/kotlin/androidx/compose/material3/Shapes
- Material 3 in Compose (display/headline/title/body/label type roles): https://developer.android.com/develop/ui/compose/designsystems/material3
- Compose carousel: https://developer.android.com/develop/ui/compose/components/carousel
- Nested radius math (inner = outer - padding): https://cloudfour.com/thinks/the-math-behind-nesting-rounded-corners/
- Material motion duration and easing: https://m1.material.io/motion/duration-easing.html
- WCAG 2.2 (1.4.3 contrast, 1.4.11 non-text contrast, 2.5.8 target size): https://www.w3.org/TR/WCAG22/
- Microcopy (short, scannable labels; users do not read long instructions): https://www.smashingmagazine.com/2024/06/how-improve-microcopy-ux-writing-tips-non-ux-writers/ and https://www.digital.nsw.gov.au/delivery/digital-service-toolkit/resources/writing-content/content-style-guide/microcopy
- Profile screen hierarchy (identity, progress, account actions): https://screensdesign.com/articles/mobile-app-profile-screen-design-examples/

Note: M3 recommends 16 dp compact margins. GymGen uses 20 because `pad` already does and the art-heavy cards breathe better; the rule is that it is the *only* margin.
