# GymGen: from demo to a real product

Review of 11 Dec 2026. Six read-only reviews covered design, user flows, app logic, retention, the backend and the business; this plan combines them. File references are to the `member-redesign` branch.

## Where it stands

- **Strong:**
  - The member app is far ahead of Indian gym software, which is mostly owner-only admin tools.
  - The Desk inbox, the calm hero cards, the status pills and the commitment screens before the notification ask all work well.
  - The retention ideas are sound and ethical.
- **Not real yet:** there is no server, and sign-in and payments are not real. A few money and check-in rules can be cheated because the phone is trusted. A real gym owner cannot set up a gym alone.
- **Over-built for a first version:** leagues, photo instants, crew chat and the shop make up about 2.4k lines. That is nearly the size of the owner side, and they carry the most moderation, storage and legal risk.

## Decisions for you

| # | Decision | Recommendation |
|---|---|---|
| D1 | Backend | **Neon Postgres + Better Auth (decided Dec 2026).** Small Hono API in `server/` holds all rules (check-in, money, desk). No realtime yet: the app polls where needed. |
| D2 | Sign-in | **Google sign-in, with an email code as fallback.** Phone OTP costs money on every free tier. Keep the phone number as a field that the owner confirms at the desk. |
| D3 | Who pays | **Gym owners (B2B SaaS).** Members in India won't pay; their streaks and crews matter because they keep members renewing. |
| D4 | Pilot scope | Pick one:<br>**A.** Turn off shop, leagues, instants and crew chat with a per-gym switch.<br>**B.** Keep all, with more to build and moderate.<br>Recommended: **A**. Keep streak, badges, reminders and referral. Turn the rest on once pilot data shows they help renewals. |
| D5 | Shop | Keep it as the long-term commerce idea, but **hide it until** GST setup, FSSAI rules for supplements, delivery or gym pickup, and returns are ready. Take it out of the tab bar until then. |
| D6 | Payments | **Free direct UPI to the gym** (no fee) as the selling point. The member pays, enters or auto-fills the UTR, and the owner confirms. A gateway (about 2% + GST) only later, and only if owners ask. |
| D7 | Price | Free up to 30 members (fees and check-in only). Pro ₹499 a month (₹4,999 a year) up to 300 members. Plus ₹999 adds staff and branches. Test ₹299, ₹499 and ₹799 across pilot gyms. |

## Phase 0: fix now, on the phone (no backend, about 1–2 weeks)

### Money and trust bugs (verified)

1. **Claim settles the wrong amount.**
   - Cause: `settleClaim` calls `pay()`, which recalculates from the current plan (`app_state.dart:968`, `:885`). Members can change their own plan (`:1113`), so a claimed ₹1,500 monthly payment can be credited as Yearly.
   - Fix: freeze plan, amount and period on the claim; settle exactly that; block plan changes while a claim waits.
2. **The claim is confirmed before the payment succeeds** (`:970`). Set it confirmed only after `pay` succeeds.
3. **Deleted people crash owner screens.** `person()` throws on missing ids (`:125`), which breaks Money, Care and alerts. Fix: `personOrNull` plus a "Deleted member" placeholder.
4. **Declined invites can still earn a referral reward.** Fix: give the reward on the friend's first confirmed payment, not on approval.
5. **Freeze and easy week rules.**
   - A freeze leaves its last week unpaused (`:985`).
   - An easy week with goal 1 promises "1 visit keeps everything" while the streak floor is 2.
   - Fix: line both up with `HabitRules.floor`.
6. **Due dates drift and payments can double.**
   - Jan 31 → Feb 28 → Mar 28: store the anchor day.
   - A double tap on Pay records two payments: add an idempotency key.
7. **Leagues.** Respect opt-out (they currently rank everyone), and leave paused weeks out of the score. Today a member pausing for illness loses 25 points.
8. **Data loss risk.** Version the saved JSON and null-check every key. Today a missing key reseeds and overwrites everything (`_load`).

### Making retention work together

9. **Reminders for people who never open the app.** The comeback and last-day reminders only appear when the app is open. Schedule them as Android alarms, as gym-day reminders already are.
10. **One message at a time.**
    - While someone is "away" (comeback), switch off missed-day, gym-day and week-start reminders.
    - At most 1 habit push a day and 3 a week; nothing from 9 PM to 6 AM; group chat notifications per crew.
11. **Fair credit for reminders.**
    - A reminder counts as a win only if it arrived while the app was closed and at least 30 minutes before the visit.
    - Keep 10% of days reminder-free to measure the real effect.
12. **Fee-aware messages.**
    - Lapsed members get no "gym day" pushes.
    - Five days before the due date, send one renewal reminder with the UPI link instead.
    - Never put streak pressure in a fee message.
13. **Owner contact log.** Record "Contacted by whom, on what date → came back within 14 days?" so owner and trainer don't chase the same person. Leave paused members out of "at risk".
14. **What works panel.** It currently reads the owner's own phone, so it is empty. Label it "after backend", or show only the member's own numbers until then.

### UX quick wins

15. **Remove demo leftovers.** Hide every "Demo:" button outside demo mode (for example `auth.dart:750`).
16. **Lapsed check-in dead end.** Add a **Pay** button on the "Pay to check in" result (`checkin.dart:28`).
17. **Fee visibility.**
    - Show a slim fee strip on Home only when the fee is due within 3 days or overdue.
    - Move Membership above the stats on You.
    - Give illness/travel pause its own line under Membership; it is hidden in the goal sheet today.
18. **Accepting and declining members.**
    - Accept opens a sheet showing the photo, the phone number with a Call button, and "Paid now? Cash / UPI / Later". Approval must not set the due date to today.
    - Decline asks for a reason, asks for confirmation, and tells the member.
19. **Overdue reminders.** Add a "Remind on WhatsApp" button on overdue and due-soon rows in Money.
20. **Streak label at large text.** "week streak" breaks inside words at large text (`you.dart:131`, `today.dart:289`). Put it on its own line, and add a 3-digit, 1.5× text test.
21. **Light-mode contrast.**
    - Grey icon buttons, chips and secondary buttons are about 1.1:1 against the page. Give them a white fill and a ≥3:1 outline.
    - Use one primary button style per screen, and labelled Accept/Decline everywhere.
22. **Small screens.**
    - Shop category labels and Money tiles are cut off at 320dp.
    - Lakh-scale totals don't fit: use "₹12.4 L".
    - The shop bag button covers prices.

## Phase 1: get the code ready for a server (about 2 weeks)

1. **One time helper (`GymClock`).** Store UTC, and work out days and weeks in Asia/Kolkata. Today the device clock decides streaks, pauses and backdated visits.
2. **UUID ids,** plus idempotency keys on money writes.
3. **Split `AppState`** (1,920 lines) into a thin facade over services: Session, Members & approvals, Billing (pay, claims, freeze), Referrals, Check-in, Habit (streak, pause, goals, reminders), Social, News and local prefs.
4. **No local/swappable repository.** The app talks to the real API (`lib/api/`) so database bugs show up early; the demo build alone keeps local data.
5. **Env.** `DATABASE_URL`, `BETTER_AUTH_SECRET` in `server/.env` (gitignored); app gets `API_URL` via `--dart-define`. Desk check-in codes last **6 hours**; desk password stored as scrypt hash; locked **Desk mode** screen in `lib/features/desk/`.

## Phase 2: Supabase backend (about 4–6 weeks)

### Tables and row rules

- **Gym as tenant; row rules (RLS) on every table:**
  - Members see their own data and approved gym-mates' public fields.
  - Trainers see their own clients, and health details only with consent.
  - Owners see their own gym.
  - The desk device can only fetch the desk code.
  - The platform team sees products and orders, never member data.
- **Tables:** `gyms`, `plans`, `profiles`, `memberships` (role, approval, plan, fee, due date, freeze), `visits`, `week_goals`, `intents`, `weekly_stats`, `badges`, `league_entries`, `crews`/`messages`, `announcements`, `payments`, `payment_claims` (UTR unique per gym), `referrals`, `devices` (push tokens), `notify_outbox`, `audit_log`, `consents`, and a private `gym_secrets`.

### Rules the server enforces

Phones can't write these directly; each goes through a server function:

| Rule | How |
|---|---|
| Check-in | `check_in(code)`: checks the code with the server clock; approved, not lapsed, not frozen, gym open; once per 90 minutes. The desk secret never leaves the server. |
| Payments | `claim_paid`, `settle_claim`, `record_payment`: one transaction that moves the due date, writes the audit log and is safe to retry. |
| Approvals and referrals | `approve_member`, `decide_referral`. The reward is given on the friend's first confirmed payment. |
| Streaks, badges, leagues | A trigger on visits, plus a weekly job (Monday 00:05 IST) that closes the week, counting pauses and closed days. |
| Notifications | An outbox → a server function → FCM (free). The server sends approvals, claims, chat while the app is closed, announcements and fee-due reminders. Personal habit reminders stay on the phone. Each kind has one owner, so nothing is sent twice. |
| Account deletion | A server function deletes photos, then the account, then cascades. |

### Fitting the free tier

**Supabase free plan:** 500 MB database, 50k monthly users, 1 GB files, 5 GB egress. It **pauses after a week with no use, and has no backups.**

- Weekly `pg_dump` with a free GitHub Actions job.
- Before upload, shrink photos: instants to about 120 KB WebP, deleted after 7 days; profile photos to about 20 KB.
- Delete chat after 90 days by default.
- Use live updates only while a chat is open; everywhere else, refresh when the app is opened or pulled down.
- Free limits hold to roughly 100 gyms. Photos run out first.

### Offline (later)

A local SQLite cache plus a queue of pending writes for messages and plans. Check-in and payments must be online.

## Phase 3: what a real SaaS needs (alongside Phase 2)

| Item | Priority |
|---|---|
| **Owner setup wizard:** gym name and area → plans → open days → UPI ID (merchant VPA recommended) → print join-QR poster → import members with "paid until" (contacts/CSV) → add trainers; then a checklist on Desk until done | P0 |
| **Desk mode:** separate login for the desk phone/tablet; screen stays on; no way back into Money; 6-digit code under the QR | P0 |
| Gym trial of 30 days, then the existing grace → read-only flow; GymGen bills gyms by UPI and the admin marks them paid | P0 |
| Enquiries/leads, trial and day passes, CSV export, adding members who have no phone | P0 |
| Terms, privacy policy, consent records, parental consent for under-18s, in-app deletion. The DPDP Act's main duties apply from 13 May 2027. The gym owns member data; GymGen processes it. | P0 |
| Crash reporting (Crashlytics or Sentry free tier); Play Store listing and data-safety form; in-app Help to a WhatsApp number | P0 |
| **Malayalam** for owner screens and reminder texts first (`flutter_localizations` + ARB files); English selectable | P0 |
| Staff role (desk only, no money totals), audit log, product analytics events, feature switches per gym | P1 |
| Family members under one phone; one person in several gyms; multiple branches | P2 |

## Phase 4: pilot

- **Who:** 3–5 independent gyms with 80–250 members each, in one city (Kochi or Thrissur). Onboard in person; free for 60 days, then paid.
- **Measure:**
  - Share of fees collected by the due date, before and after.
  - Owner active days per week (target 5 or more).
  - Share of members who install (target 40% or more).
  - Check-ins per member per week.
  - Week-4 survival of newcomers.
  - 60-day renewal rate.
  - Reactivation after a comeback message or owner contact.
  - Reminder opt-out rate.
  - Paid conversion.
- **Then decide** which switched-off features come back, and what more the backend needs.

## One retention loop

| Member stage | What the app does | What the owner or trainer sees |
|---|---|---|
| Waiting for approval | Why + promise, then the notification permission ask | Join request with photo and phone |
| Days 0–30 | Welcome, gym-day reminders, week-1 goal of 2, first badge; at most 1 push a day | "New, no visit in 5 days"; trainer tasks in week 1 and week 3 |
| Habit (week 4+) | Weekly streak, freezes, Iron Society, opt-in league; at most 3 pushes a week | Week-4 survival by cohort |
| Missed a usual day | One hopeful missed-day message: "never miss twice" | Slipping line |
| Away 7–42 days | Weekly comeback reminder only, with an easy week offered | At-risk list, WhatsApp, contact log |
| Fee due (−7 days to end of grace) | Renewal reminder with UPI link; offer a pause; no habit pushes if lapsed | Renewals card, renewal rate |
| Over 42 days or lapsed | The app goes quiet | A personal WhatsApp from the owner; win-back offer |
| Loyal member | Referral prompt after a badge or a perfect month | Approve referral |

## Keep as they are

- Hero cards with one big number per tab; status pills; presence ring.
- The Desk as one inbox.
- One-tap check-in from the Home streak card.
- Commitment screens before the permission ask.
- Hopeful, never-shaming wording, with the test that guards it.
- Freezes are never sold.
- Lakh formatting.
- Text-scale tests.

## Sources

- **Supabase:** [pricing](https://supabase.com/pricing), [regions](https://supabase.com/docs/guides/platform/regions), [SMTP](https://supabase.com/docs/guides/auth/auth-smtp)
- **Neon:** [regions](https://neon.com/docs/introduction/regions), [pricing](https://neon.com/pricing)
- **Firebase:** [pricing](https://firebase.google.com/pricing); phone SMS: [Identity Platform pricing](https://cloud.google.com/identity-platform/pricing)
- **Razorpay:** [UPI charges](https://razorpay.com/blog/upi-charges-explained-mdr-vs-platform-fees/)
- **DPDP Rules:** [PIB](https://pib.gov.in/PressReleasePage.aspx?PRID=2190655), [Khaitan note](https://www.khaitanco.com/sites/default/files/2025-11/ERGO%20-%20Digital%20Personal%20%20Data%20Protection%20Rules%20-%2015%20November%202025.pdf)
- **Competitors:**
  - [MyGymDesk](https://www.capterra.com/p/10040954/MyGymDesk/)
  - [Jymtra](https://www.getapp.com/all-software/a/jymtra/)
  - [GymCare](https://www.softwareadvice.com/product/551004-GymCare/)
  - [Indian pricing overview](https://easygymsoftware.com/blog/gym-software-pricing-in-india)
