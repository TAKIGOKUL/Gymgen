# Notification research: Duolingo and Indian consumer apps (Dec 2026)

## What is public
- **Duolingo:** a published algorithm, the "sleeping, recovering bandit" (Yancey & Settles, KDD 2020).
- **Flipkart, Amazon, Swiggy, Instamart, Blinkit, Zepto, Rapido:** no engineering write-up on notification ranking turned up. What exists is marketing teardowns, plus academic papers from large platforms on the same problem. The patterns below are what those sources agree on. Treat the app-specific claims as observed behaviour, not documented internals.

## Patterns
| # | Pattern | Who does it | Source quality | In GymGen |
|---|---|---|---|---|
| 1 | Pick the wording per person from a pool. Favour what worked, rest what was just used, skip what doesn't fit. | Duolingo | Paper | Yes: `pickNudge`, recovering bandit with "sleeping" templates |
| 2 | Send when the person usually acts | Duolingo, Swiggy (meal times), quick commerce (habit hours) | Paper / teardown | Yes: `remindAt` uses usual visit hour or the time they said |
| 3 | Decide whether to send at all. Score = chance of acting × value − fatigue cost. | Large platforms (RL volume-control papers) | Papers | Partly: weekly cap, one a day, quiet hours. Now also learns the cap per person (`habitCap`) |
| 4 | Learn which kinds of notification each person cares about, and turn the others down | All of them (opt-out rate is their key fatigue signal) | Papers / practitioner | **New:** `notify_rank.dart`. Per-topic tap rate sets loud / normal / quiet channel |
| 5 | Transactional first, never throttled (order, ride, payment) | Amazon, Flipkart, Swiggy, Rapido | Observed | **New:** fee and desk topics are essential, never quietened |
| 6 | Event triggers in real time (driver arriving, back in stock, price drop) | Rapido, Blinkit, Flipkart | Observed | **New:** buddy at the gym now, payment to confirm, join request, new client |
| 7 | Scarcity and urgency ("only 2 left", countdowns) | Blinkit, Flipkart sales | Teardown, criticised | **Not used.** Causes fatigue and distrust; the Duolingo study says keep it kind |
| 8 | Witty, topical copy | Zomato, Swiggy, Blinkit | Observed | Partly: emoji + short hopeful lines, no guilt |
| 9 | A holdout to measure lift | Duolingo, all large platforms | Paper | Yes: `restDay`, 1 day in 10 without a reminder |
| 10 | Several updates folded into one summary | Amazon, Flipkart | Observed | **New:** quiet updates fold into one silent "n updates" |
| 11 | Credit a reminder only if the action follows within a window | Duolingo (2 h) | Paper | Yes: 30 min to 6 h after the reminder counts as a win |

## GymGen journey coverage after this change
| Moment | Notification | Topic |
|---|---|---|
| Approved by gym | "You're in at {gym}" | news |
| Joined, never came | Two first-visit reminders (bandit picks the wording), then silence | habit |
| First check-in | "First visit done" | milestone |
| Each gym day / one left / last chance / missed day / Monday | Existing habit reminders | habit |
| Mid-workout | Finish strong | habit |
| Weekly goal done | Celebration | habit |
| Badge earned | "New badge: …" | milestone |
| Buddy checks in | "{name} is at the gym" (within 90 min) | buddy |
| Away 7 / 14 / 28 days | Welcome-back plan, then stop | habit |
| Fee in 5 days, fee 1 day late | Plain fee note | fee |
| Chats, likes, gym posts | Existing | chat / like / news |
| Owner: join request, UPI claim to confirm, 8 PM day summary | New | desk |
| Trainer: new client | New | desk |

## Still not done
- Push from the server (FCM). Today all notifications are built on the phone: scheduled alarms when the app is closed, live alerts while it runs. Events from others (a buddy's check-in, a join request) only arrive once the app syncs. Real-time delivery with the app closed needs Firebase Cloud Messaging sent from the Neon function.
- A send/no-send model (pattern 3) trained on the logged sends and taps, once there is enough data.

## Sources
- Yancey & Settles, A sleeping, recovering bandit for recurring notifications, KDD 2020
- Offline RL for Mobile Notifications: https://arxiv.org/pdf/2202.03867
- Should I send this notification?: https://www.alphaxiv.org/abs/2202.08812v1
- RL-based delivery frequency control (AAAI 2021): https://arxiv.org/html/2012.10858
- Decision Transformers for notifications (2025): https://arxiv.org/pdf/2509.02458
- Personalized execution time optimization: https://arxiv.org/pdf/2203.06158
- Notification ranking design: https://interview.clozo.ai/blog/design-notification-ranking.html
- E-commerce notification fatigue (IJPREMS 2025): https://www.ijprems.com/uploadedfiles/paper/issue_1_january_2025/38174/final/fin_ijprems1736960206.pdf
- Quick commerce notifications and offers (IJSDR): https://ijsdr.org/papers/IJSDR2601107.pdf
- Blinkit digital marketing: https://omrdigital.com/case-studies/blinkits-digital-marketing-case-study/
- Swiggy contextual push: https://www.markhub24.com/post/swiggy-s-contextual-push-notification-campaigns
- Annoyance economy (Flipkart et al.): https://www.mxmindia.com/columns/enough-of-the-attention-economy-what-are-you-doing-about-annoyance/
