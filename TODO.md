# GymGen — To-do

Updated 2026-12-18. From the earlier review plus what this batch left open.
Order: what blocks shipping first, then quality, then features.

---

## 1. Security — must fix before launch

- [ ] **Real sign-in.** `signInCloud(phone)` signs in with only a phone number, no OTP.
      Add phone OTP (better-auth is already on the server).
- [ ] **Lock the sync endpoints.** `/v1/sync/restore` and `/v1/sync/gym` return the whole merged
      world to anyone who asks. Return only the caller's gym, and only after auth.
- [ ] **Stop open writes.** `/v1/sync/state` lets anyone overwrite data. Require a session, and
      check the writer owns the rows it sends.
- [ ] **Move to the real API.** `server/src/app.ts` has proper endpoints that the app never calls;
      the app still syncs whole state files.
- [ ] **QR check-in across phones.** `checkInWith` uses a per-device random `_secret(gymId)` that is
      never synced, so the desk QR from one phone fails on another. Make the secret server-side.
- [ ] **Rules run on the phone.** Points, streaks and fees trust the device clock and local code.
      Recheck on the server.
- [ ] **Desk lockout DoS, no rate limits, unchecked amounts.** Add rate limits and validate
      payment amounts on the server.

## 2. Tests and release

- [ ] Fix the widget tests still failing after the redesigns (`screens_test.dart`, `gym_setup_test.dart`).
- [ ] `levels_sim_test` "6 days normal volume" passes alone but can time out under a full
      parallel run. Give it a longer timeout.
- [ ] Light mode: no full pass since the restyle. Walk every tab in light mode on the phone.
- [ ] Commit, then push when you say.

## 3. Open pieces of this batch

- [ ] **Public rankings (Elite and Beast).** Gym, state (from PIN) and all-India lists need a
      server endpoint that combines gyms. In-gym leagues work now.
- [ ] **Progress photos for trainers.** The client timeline shows sets, check-ins, weigh-ins and the
      note. Photos need cloud storage first (images are only on the phone today).
- [ ] **Retention (server).** Delete a left member's record 3 years after `leftOn`; reminders at
      2 years 6 months and 30 days before. Not started.
- [ ] **Reminders by SMS or email.** Desk reminders go in-app only for now.
- [ ] **Undoing a "leaving" notice.** Undo clears the end date, but the owner's notice stays in
      their inbox.
- [ ] **Push notifications** for kudos, class waitlist promotions and trainer programs (in-app
      inbox only today).

## 4. UX and design follow-ups from the review

- [ ] Fewer layers: art cards still stack art, scrim, border and glow. Keep toning down one card type at a time.
- [ ] Shop "Super deals" is still a horizontal carousel; the rest of Shop uses grids.
- [ ] Notification rules ("algorithm of notification") for tips, quotes and nudges.
- [ ] One clear primary action per screen; review the trainer Home deck against the Clients tab.
- [ ] Empty states with one action each (new gym, new trainer, new member).

## 5. Feature ideas (not started)

- [ ] Member: share a finished workout as a story card.
- [ ] Owner: income forecast from the renewals pipeline; export for accounts.
- [ ] Trainer: reusable program templates across clients.
- [ ] Classes: trainer assigned to a class; a check-in counts as attended.

---

## Done in this batch

- Six levels only (Rookie to Beast): each level has its own workouts, sets, reps and rest; Beginner,
  Intermediate and Advanced are gone, along with the sign-up "Experience" step.
- Finish screen counts the whole workout, including resumed sets.
- Rest screen: a look back at your last set (reps against target, weight advice), a cue for the
  next set, something to do while resting, and new quotes.
- You page: one card with streak, week, level, points and rank; a detailed Progress card; Badges on
  the page (out of settings); Log out at the bottom; Settings stays in the top bar.
- League page: weekly challenge with a target per league.
- Home: classes, buddy activity with one-tap kudos, latest gym post.
- Trainer: Needs attention first; traffic light, last visit, adherence and next session per client;
  one-tap "Missed you this week 💪"; program builder; client timeline.
- Owner Desk: live check-ins today, the members/overdue/join bar, three action tiles with one-tap
  reminders, classes with waitlists. Money: renewals pipeline and payment link.
- todo.txt items: ended memberships settle on launch and sync; gym moves carry history and charge
  points; level alerts shown; Stop membership with Undo; owner sees "leaving".
- Keyboard closes when a page closes or the tab changes. Full-screen (immersive) mode.
- Visual: card titles shrink to fit, borders stay visible on lime tiles, softer art borders.
- New test suite: `test/batch_features_test.dart`.
