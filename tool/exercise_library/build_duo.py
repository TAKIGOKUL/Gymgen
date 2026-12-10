"""GymGen research: Duolingo teardown (observed on a real phone, 10 Dec 2026) plus
published research, and how GymGen can apply each idea.
Usage: python3 tool/exercise_library/build_duo.py SCREENS_DIR OUT.pdf
SCREENS_DIR holds the redacted JPEGs named NNNN.jpg (names and usernames blurred).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build as B  # noqa: E402  (fonts, styles, tables, page frame)
from reportlab.lib.colors import HexColor  # noqa: E402
from reportlab.lib.units import mm  # noqa: E402
from reportlab.platypus import CondPageBreak, Image, KeepTogether, NextPageTemplate, PageBreak, Paragraph, Spacer, Table, TableStyle  # noqa: E402

P, table, HEAD, CELL, CELLB, CELLM, BODY, SMALL, H1, H2 = B.P, B.table, B.HEAD, B.CELL, B.CELLB, B.CELLM, B.BODY, B.SMALL, B.H1, B.H2
CAP = B.st('cap', 'A', 7, 8.8, B.MUTED, alignment=1)
BUL = B.st('bul', 'A', 9.3, 13, leftIndent=10, firstLineIndent=-8, spaceAfter=2.5)
NOTE = B.st('note', 'A', 8.6, 12, B.LEAF)
SHOTS = ''

REFS = {
    1: 'Mazal J. How Duolingo reignited user growth. Lenny\'s Newsletter (2022). lennysnewsletter.com/p/how-duolingo-reignited-user-growth',
    2: 'Duolingo. The growth model that unlocked Duolingo\'s growth. blog.duolingo.com/growth-model-duolingo',
    3: 'Duolingo Inc. Q4 2024 shareholder letter (SEC Form 8-K, Feb 2025): DAU/MAU 34.7%, 40M+ DAUs, 10M+ year-long streaks. sec.gov',
    4: 'Duolingo Inc. Q1 2025 shareholder letter: "Dead Duo" campaign, 1.7B organic impressions. sec.gov',
    5: 'Yancey KP, Settles B (2020). A sleeping, recovering bandit algorithm for optimizing recurring notifications. KDD 2020. research.duolingo.com/papers/yancey.kdd20.pdf',
    6: 'Duolingo. Hi, it\'s Duo: the AI behind the meme. blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme',
    7: 'Settles B, Meeder B (2016). A trainable spaced repetition model for language learning. ACL 2016 (P16-1174).',
    8: 'Duolingo. How we learn how you learn. blog.duolingo.com/how-we-learn-how-you-learn',
    9: 'Duolingo. Friend Streak. blog.duolingo.com/friend-streak (22% more likely to complete the daily lesson).',
    10: 'Duolingo. Product lessons from Friend Streak. blog.duolingo.com/product-lessons-friend-streak',
    11: 'Duolingo. How the Duolingo streak builds habit. blog.duolingo.com/how-duolingo-streak-builds-habit',
    12: 'Adweek. Duolingo\'s Duo owl marketing strategy. adweek.com/brand-marketing/duolingo-duo-owl-marketing-strategy',
    13: 'Duolingo. Duolingo Leagues and leaderboards. blog.duolingo.com/duolingo-leagues-leaderboards',
    14: 'Deconstructor of Fun. Duolingo mechanics: leagues and streaks (third-party teardown). duolingo.deconstructoroffun.com',
    15: 'Boykis V. Duo, the push, and the bandits. Normcore Tech. newsletter.vickiboykis.com/archive/duo-the-push-and-the-bandits',
    16: 'uxdesign.cc. I neglected my Duolingo for 20 days after signing up: here is every email they sent me.',
}


def shots(items, per=5, w=31 * mm):
    """A row of phone screens with captions. items: (screen number, caption)."""
    h = w * 1202 / 540
    cells, caps = [], []
    for n, cap in items:
        cells.append(Image(f'{SHOTS}/{n:04d}.jpg', width=w, height=h))
        caps.append(Paragraph(cap, CAP))
    while len(cells) < per:
        cells.append('')
        caps.append('')
    t = Table([cells, caps], colWidths=[(B.W - 2 * B.M) / per] * per)
    t.setStyle(TableStyle([('ALIGN', (0, 0), (-1, -1), 'CENTER'), ('VALIGN', (0, 0), (-1, -1), 'TOP'),
                           ('TOPPADDING', (0, 0), (-1, -1), 2), ('BOTTOMPADDING', (0, 0), (-1, -1), 2)]))
    return KeepTogether([t, Spacer(1, 6)])


def bullets(items):
    return [Paragraph(f'•  {t}', BUL) for t in items]


def gym(text):
    """'For GymGen' call-out under a section."""
    t = Table([[Paragraph(f'<b>For GymGen.</b> {text}', NOTE)]], colWidths=[B.W - 2 * B.M])
    t.setStyle(TableStyle([('BACKGROUND', (0, 0), (-1, -1), B.MIST), ('LEFTPADDING', (0, 0), (-1, -1), 8),
                           ('RIGHTPADDING', (0, 0), (-1, -1), 8), ('TOPPADDING', (0, 0), (-1, -1), 6), ('BOTTOMPADDING', (0, 0), (-1, -1), 6)]))
    return KeepTogether([Spacer(1, 4), t, Spacer(1, 6)])


def head(story, section, title, lead):
    story += [PageBreak(), B.Section(section), Paragraph(title, H1), Paragraph(lead, BODY), Spacer(1, 6)]


def summary(story):
    story += [B.Section('Summary'), Paragraph('What Duolingo does, and what GymGen should copy', H1),
              Paragraph('A walk-through of Duolingo on Android was recorded screen by screen (70 screens, 10 Dec 2026), from the splash screen '
                        'through a returning-user flow, a lesson, the home path, quests, leagues, the friend feed, streaks, the shop and the paid '
                        'plans. It is combined with Duolingo\'s own research papers, engineering blog and shareholder letters. Names and usernames '
                        'in the screenshots are blurred.', BODY), Spacer(1, 6),
              Paragraph('The one idea behind everything', H2),
              Paragraph('Duolingo grew daily users about 4.5x by optimising one number: the share of <b>current</b> users who come back '
                        '(current user retention rate, CURR). Its growth model showed a small rise in CURR beat any gain in new sign-ups, so '
                        'streaks, leagues, quests and reminders are all tools for one job: bring yesterday\'s learner back today [1, 2]. In Q4 '
                        '2024 34.7% of monthly users used it every day, and over 10 million kept a streak of a year or more [3].', BODY),
              Paragraph('Ten things to take for GymGen', H2)]
    rows = [[P(h, HEAD) for h in ('#', 'Duolingo does', 'GymGen version', 'Effort')]]
    for i, (d, g, e) in enumerate([
        ('Streak, with freezes you buy or earn', 'Weekly gym streak (hit your planned days each week), with rest-day freezes', 'M'),
        ('Leagues: weekly board of 30, promote and demote', 'Weekly leagues inside each gym or across gyms, XP from sessions', 'M'),
        ('Daily, weekly and friends quests with chests', 'Daily and weekly quests; buddy quests with one friend', 'M'),
        ('Friend streaks with up to 5 friends (+22% daily completion)', 'Gym-buddy streaks: both check in on the same week', 'S'),
        ('Feed of milestones with likes', 'Instants plus auto milestone cards (PRs, streaks) with kudos', 'S'),
        ('Personal goal and commitment during onboarding', 'Days per week, level (B1-A3 stage), "I\'m committed" screen', 'S'),
        ('Notification permission asked after a promise', '"I\'ll remind you on your gym days" before the system prompt', 'S'),
        ('A learning algorithm picks which reminder to send', 'Rotate reminder templates, favour fresh ones that worked (bandit)', 'L'),
        ('Spaced review of weak words', 'Re-surface lifts not trained recently; deload and form refreshers', 'M'),
        ('Seasonal events and limited badges', 'Monthly challenges set by the gym owner, with badges', 'M'),
    ], 1):
        rows.append([P(str(i), CELLB), P(d), P(g), P(e, CELLB)])
    story.append(table(rows, [8 * mm, 72 * mm, 84 * mm, 14 * mm]))
    story += [Spacer(1, 4), Paragraph('Effort: S = days, M = a week or two, L = needs a server and data.', SMALL)]


def journey(story):
    head(story, 'First minutes', 'The first minutes: a returning user',
         'The account used here had learned German before, so Duolingo ran its "welcome back" flow instead of a fresh sign-up. '
         'Every step asks one question, with the owl speaking and a single green button.')
    story.append(shots([(1, 'Splash: "Learn for free. Forever."'), (20, 'Comeback greeting uses your name'),
                        (23, 'Where did you see us? (marketing attribution)'), (29, 'Why are you learning?'), (31, 'How much do you know?')]))
    story.append(shots([(35, 'Daily goal: 3, 10, 15 or 30 min'), (36, '"50 words in your first week"'),
                        (37, 'Promise first, then the system prompt'), (38, '"Give Duo a home" (widget)'), (39, 'Straight into a review lesson')]))
    story += bullets([
        '<b>Attribution survey on screen one of the flow.</b> Options: Google Search, TV, Pokémon, YouTube, Facebook/Instagram, TikTok, '
        'news, notifications. This is how they measure which marketing works without tracking pixels.',
        '<b>Goal framed as identity.</b> Casual, Regular, Serious, Intense; the button reads "I\'m committed", not "Continue".',
        '<b>Concrete outcome.</b> "That\'s 50 words in your first week!" turns minutes a day into a result.',
        '<b>Permission priming.</b> Duo says "I\'ll remind you to practice so it becomes a habit!" and the button is "Remind me to practice". '
        'Only then does Android\'s permission box appear, so people say yes to a promise they already accepted.',
        '<b>Widget ask.</b> "And I\'ll cheer you on from your home screen": a home-screen widget keeps the streak visible all day.',
        '<b>Value before account.</b> The flow ends in a lesson, not a form.',
    ])
    story.append(gym('Onboarding: goal (2-6 gym days a week) with an "I\'m committed" button, experience level mapped to the B1-A3 stages '
                     'from the Progression Path, a result statement ("12 sessions this month"), then "I\'ll remind you on your gym days" '
                     'before the notification prompt, then a widget offer. Add a "How did you hear about this gym?" step: owners get '
                     'free attribution data.'))


def lesson_home(story):
    head(story, 'Lesson and home', 'A lesson, and the home path',
         'Lessons are short, tap-only exercises with instant feedback. The home screen is a single winding path of locked nodes: '
         'there is always exactly one obvious next step.')
    story.append(shots([(40, 'Lesson: tap the matching pairs'), (45, 'Home: unit banner and path'),
                        (43, 'Seasonal event, 21 days'), (67, 'Course switcher and score 10.0'), (61, 'Practice hub')]))
    story += bullets([
        '<b>Top bar = the three habits.</b> Course flag with score, streak flame, energy. The bottom bar has six tabs: Home, Quests, '
        'Leagues, Feed, Super, More.',
        '<b>One next step.</b> The path shows the current node lit and everything after it locked; side badges show live events (21 days, 11 days).',
        '<b>Events.</b> "Falstaff\'s Snow Day": do lessons to earn puzzle pieces and unlock new outfits, ending in 21 days.',
        '<b>Practice hub.</b> Mistakes, Words, Listen, Speak (each with a count badge), Stories, Radio, and Video Call for Super users.',
        '<b>Spaced repetition.</b> Half-life regression predicts, word by word, the chance you still remember it: p = 2<super>-t/h</super>, '
        'where t is time since practice and h the word\'s half-life learned from your history. It cut prediction error by over 45% and '
        'raised daily engagement 12% in a live test [7, 8]. "Mistakes" and "Words" are where those weak items come back.',
    ])
    story.append(gym('The member home should be a path, not a menu: today\'s workout as the lit node, the next sessions locked behind it. '
                     'A "Practice hub" equivalent is the warm-up, mobility, stretching and yoga routines already in the Progression Path. '
                     'Spaced review becomes: lifts not done for 2+ weeks come back as a form-refresher set, and weak points reappear more often.'))


def streaks(story):
    head(story, 'Streaks', 'Streaks: the habit engine',
         'The streak is the number of days in a row with at least one lesson. Duolingo\'s own data: the longer the streak, the stronger '
         'the pull to keep it [11]. Everything around it exists to stop a streak from ending by accident.')
    story.append(shots([(65, 'Streak: personal / friends, calendar'), (58, 'Shop: Streak Freeze, 600 gems'),
                        (63, 'Profile: 5 friend-streak slots'), (47, 'Daily quest: "Start a streak"')], per=5))
    story += bullets([
        '<b>Streak screen.</b> Two tabs (Personal, Friends), a monthly calendar, a share button, and an alert "You\'re out of Streak Freezes! Get more".',
        '<b>Freezes.</b> A Streak Freeze protects one missed day; you can hold up to 2 at once; it costs 600 gems in the shop.',
        '<b>Streak Society.</b> Locked until a 7-day streak; members get exclusive rewards. A goal right after the first week.',
        '<b>Friend streaks.</b> Up to 5 friends, each must accept. Learners with at least one are 22% more likely to finish their daily '
        'lesson, and more friend streaks raise it further [9, 10].',
        '<b>Scale.</b> Over 10 million people hold a streak of a year or longer [3].',
    ])
    story.append(gym('A daily streak is wrong for lifting: rest days are part of training. Use a <b>weekly streak</b> ("weeks in a row '
                     'you hit your planned days"), with each planned rest day protected automatically and 1-2 freezes for illness or '
                     'travel. Add a 4-week "Iron Society" milestone and gym-buddy streaks (both of you hit your week). Never shame a missed day.'))


def leagues(story):
    head(story, 'Leagues and quests', 'Leagues, quests and the feed',
         'Leagues turn XP into a weekly race against strangers of similar activity; quests give daily and weekly targets; the feed makes '
         'other people\'s progress visible.')
    story.append(shots([(51, 'Welcome to Leaderboards'), (52, 'Ruby League: join by doing a lesson'),
                        (47, 'Quests: friends, daily, upcoming'), (55, 'Feed: milestones and likes (names blurred)'), (63, 'Add friends, QR code')]))
    story += bullets([
        '<b>Leagues.</b> A weekly board of 30 learners ranked by XP; the top climbs a tier, the bottom drops, the rest stay. Tiers run from '
        'Bronze to Diamond [13, 14]. You only join the week\'s board after your first lesson, so boards hold active people.',
        '<b>Why strangers.</b> Duolingo found that being close in activity mattered more than being friends, so boards match people by '
        'engagement [1].',
        '<b>Quests.</b> Daily quests with a countdown (4 h left), a Friends Quest you can join after a lesson, and upcoming chests '
        '"revealed in 6 days" that tease next week.',
        '<b>Feed.</b> Cards for friend streaks (775 days), combos (x300), long streaks (300 and 1200 days), each with likes (up to 36,062) '
        'and comments, plus Duolingo editorial cards.',
        '<b>Friends.</b> Add Friends and a QR code on the profile; following and followers counts.',
    ])
    story.append(gym('Leagues per gym (members already share a place) with XP from sessions, sets and check-ins, capped per day so '
                     'nobody over-trains for points. Quests: "3 sessions this week", "try one new exercise", "bring a buddy". The feed '
                     'already exists as Instants: add automatic milestone cards (new PR, 4-week streak) with one-tap kudos.'))


def money(story):
    head(story, 'Money', 'How it makes money',
         'Free forever is the promise; the paid layer removes friction (energy, ads) and adds AI conversation. Prices are shown in rupees.')
    story.append(shots([(56, 'Super, Super Family (6), Lite with ads'), (66, 'Energy 25/25: recharge, ad, widget'),
                        (58, 'Gems: 1200 for Rs 89'), (59, 'Video Call with Lily (AI)'), (61, 'Practice: Super-only items')]))
    story += bullets([
        '<b>Three plans.</b> Super (unlimited energy, unlimited Video Call, no ads), Super Family (the same for up to 6 people), Lite with ads '
        '(double daily energy, faster recharge). All offered as "Try 1 month for Rs 0".',
        '<b>Energy.</b> Lessons cost energy (25 max). Refill with gems (350), by watching an ad (+5), for free once (+5), or via a "Widget '
        'Boost" (new): adding the widget earns energy.',
        '<b>Gems.</b> 1,200 for Rs 89, 3,000 for Rs 179, 6,500 for Rs 349; spent on freezes, energy and chests.',
        '<b>AI.</b> Video Call with the character Lily is the headline Super feature.',
    ])
    story.append(gym('Do not limit workouts with energy: the gym membership is already the paywall. Borrow the <b>widget boost</b> idea '
                     '(reward adding the widget), the <b>family plan</b> (couple or family memberships), the <b>free-month trial</b> for '
                     'owner add-ons such as a personal trainer, and an in-app currency only for cosmetic rewards and freezes.'))


def notifications(story):
    head(story, 'Reminders', 'Notifications and reminders',
         'No notification arrived during the recording, so this part comes from Duolingo\'s published work and the permission flow seen in the app.')
    story += bullets([
        '<b>Which message.</b> A "sleeping, recovering bandit" picks the reminder template for each person, each day. "Sleeping" means some '
        'templates are not allowed for some people (a streak message needs a streak). "Recovering" means a template that was not used '
        'for a while works better again, so fresh messages are favoured over repeats [5, 6].',
        '<b>What it learns from.</b> 200 million reminders, each with the template used and whether the learner did a lesson within 2 hours [5].',
        '<b>Tone.</b> Duo is funny and a little guilt-trippy, and the brand leans into the "passive-aggressive owl" meme [15].',
        '<b>Timing.</b> Reminders go at the learner\'s usual practice time, with a last-chance alert before a streak ends; e-mails follow '
        'when the app goes unopened for days [14, 16].',
        '<b>Personal.</b> Messages use your name, language and current streak.',
    ])
    rows = [[P(h, HEAD) for h in ('When', 'Example GymGen reminder', 'Rule')]]
    for w, m, r in [('Planned gym day, 1 h before usual time', '"Leg day today. Rack 3 is free at 6."', 'Only on planned days'),
                    ('Week streak at risk', '"One session left to keep your 5-week streak."', 'Max once a day'),
                    ('Buddy checked in', '"Arun is at the gym now."', 'Only mutual buddies'),
                    ('Missed a week', '"Welcome back plan: an easier B-stage week."', 'Then stop after 3 tries'),
                    ('Owner post', '"Iron Gym: new squat racks are in."', 'Pinned Instants only')]:
        rows.append([P(w, CELLB), P(m), P(r, CELLM)])
    story.append(table(rows, [52 * mm, 78 * mm, 48 * mm]))
    story.append(gym('Start with a fixed set of 15-20 templates rotated so the same one never repeats within a week. Log which template was '
                     'sent and whether the member checked in within 3 hours: that log later trains a bandit like Duolingo\'s. Keep it kind: '
                     'no guilt for rest days, quiet hours at night, and a one-tap "pause reminders for a week".'))


def marketing(story):
    head(story, 'Marketing', 'Marketing: a character, not ads',
         'Duolingo calls its marketing "social-first": short, funny, culturally current videos starring Duo the owl, instead of paid ads.')
    story.append(shots([(23, 'Attribution: where did you see us?'), (36, 'Outcome framing'), (65, 'Share button on the streak'),
                        (55, 'Milestones made to be liked')]))
    story += bullets([
        '<b>Social-first team.</b> A large in-house social team runs TikTok, YouTube, Instagram and X with an "unhinged" owl persona [12].',
        '<b>Stunts.</b> A 5-second Super Bowl ad; the 2025 "Dead Duo" campaign (the owl "died") reached 1.7 billion organic impressions '
        'at almost no cost [3, 4].',
        '<b>The product is the ad.</b> Streak screenshots, league wins and Duo\'s reminders are memes people share for free.',
        '<b>Measure it.</b> The in-app "Where did you see us?" survey lists TikTok, YouTube, Instagram, TV and even Pokémon, so the team '
        'knows which channel brought each user.',
        '<b>Results.</b> 51% more daily users in 2024, over 40 million a day [3].',
    ])
    story.append(gym('Give each gym a mascot-free but personal voice: owners post Instants, members share streak and PR cards '
                     'designed for Instagram stories with the gym\'s name on them. A share card for "4-week streak at Iron Gym" is free '
                     'local advertising. Add the "How did you hear about us?" question to member sign-up.'))


def plan(story):
    head(story, 'Build plan', 'Build plan for GymGen',
         'Ordered so each step works on its own and feeds the next. The measure of success is the same as Duolingo\'s: the share of '
         'this week\'s members who come back next week.')
    rows = [[P(h, HEAD) for h in ('Phase', 'Build', 'Measure')]]
    for ph, b, m in [
        ('1. Habit', 'Onboarding goal + commitment, weekly streak with rest-day protection and freezes, streak screen with calendar, '
                     'permission priming, home widget', 'Week-2 return rate'),
        ('2. Social', 'Gym-buddy streaks (up to 5), milestone cards in Instants with kudos, add friends by QR, share cards', 'Members with 1+ buddy'),
        ('3. Competition', 'Weekly gym league of up to 30, XP from sessions with a daily cap, promotion zones; daily and weekly quests',
         'Sessions per member per week'),
        ('4. Smart reminders', 'Template rotation with logging; later a bandit chooses the template; quiet hours', 'Check-ins within 3 h of a reminder'),
        ('5. Owner tools', 'Monthly challenges and badges, attribution answers, retention dashboard (current, new, returning members)', 'Owner weekly use'),
    ]:
        rows.append([P(ph, CELLB), P(b), P(m, CELLM)])
    story.append(table(rows, [28 * mm, 110 * mm, 40 * mm]))
    story += [Spacer(1, 8), Paragraph('Numbers to track (Duolingo\'s growth model, adapted)', H2)]
    rows = [[P(h, HEAD) for h in ('Metric', 'Meaning')]]
    for k, v in [('Weekly active / monthly active', 'How habitual the app is. Duolingo daily/monthly: 34.7% [3].'),
                 ('Current member retention', 'Of members active last week, the share active this week. The number Duolingo found mattered most [1, 2].'),
                 ('New member retention', 'Of members who joined last week, the share active this week.'),
                 ('Resurrection', 'Inactive 4+ weeks, back this week.'),
                 ('Streak length', 'Median weekly streak, and the share with 4+ and 12+ weeks.')]:
        rows.append([P(k, CELLB), P(v)])
    story.append(table(rows, [52 * mm, 126 * mm]))
    story += [Spacer(1, 8), Paragraph('Avoid', H2)] + bullets([
        'Guilt about rest days or injuries: training needs recovery, unlike language practice.',
        'XP for volume without a cap: it rewards over-training and junk sets.',
        'Energy or limits on workouts: the membership already pays for access.',
        'Public leaderboards for body weight or body measurements.',
    ])


def references(story):
    story += [PageBreak(), B.Section('Sources'), Paragraph('Sources and limits', H1),
              Paragraph('Observed: one Android session on 10 Dec 2026 (India, rupee prices) with a returning account; features vary by region, '
                        'account and A/B tests. Not observed: live notifications, league results at week end, a brand-new sign-up. League '
                        'cut-offs differ between third-party guides; the app\'s own green and red zones are authoritative.', BODY), Spacer(1, 6)]
    for k in sorted(REFS):
        story.append(Paragraph(f'<b>[{k}]</b>  {REFS[k]}', B.st(f'r{k}', 'A', 8.3, 11.6, leftIndent=14, firstLineIndent=-14, spaceAfter=4)))


def cover(c, doc):
    B.cover_bg(c)
    cx, cy = B.W * 0.7, B.H * 0.68
    for r, col in [(78, '#1B4A1A'), (64, '#22601F'), (50, '#367C28'), (36, '#4CAE38'), (22, '#66E048')]:
        c.setFillColor(HexColor(col))
        c.circle(cx, cy, r * mm, stroke=0, fill=1)
    c.setFillColor(B.CREAM)
    c.setFont('AB', 13)
    c.drawString(B.M + 4, B.H * 0.36, 'GymGen research')
    c.setFont('AB', 44)
    c.drawString(B.M, B.H * 0.36 - 20 * mm, 'Lessons from')
    c.drawString(B.M, B.H * 0.36 - 37 * mm, 'Duolingo')
    c.setFont('A', 12)
    c.setFillColor(HexColor('#BFD8B6'))
    c.drawString(B.M + 2, B.H * 0.36 - 50 * mm, 'Onboarding, streaks, leagues, quests, reminders, money and marketing,')
    c.drawString(B.M + 2, B.H * 0.36 - 56 * mm, 'observed on a real phone, and how GymGen can use each one.')
    x = B.M + 2
    for n, label in [('70', 'screens recorded'), ('34.7%', 'daily / monthly users'), ('+22%', 'with a friend streak'), ('16', 'sources')]:
        c.setFillColor(B.SIG)
        c.setFont('AB', 22)
        c.drawString(x, 30 * mm, n)
        c.setFillColor(HexColor('#BFD8B6'))
        c.setFont('A', 9)
        c.drawString(x, 24 * mm, label)
        x += 44 * mm


def main(shots_dir, out_pdf):
    global SHOTS
    SHOTS = shots_dir
    story = [NextPageTemplate('body'), PageBreak()]
    summary(story)
    journey(story)
    lesson_home(story)
    streaks(story)
    leagues(story)
    notifications(story)
    money(story)
    marketing(story)
    plan(story)
    references(story)
    doc = B.Doc(out_pdf)
    doc.title = 'GymGen research: lessons from Duolingo'
    doc.label = 'Duolingo study'
    doc.footer = 'Research notes. Screens recorded 10 Dec 2026; names blurred. Duolingo is a trademark of Duolingo, Inc.'
    doc.pageTemplates[0].onPage = cover
    doc.build(story)


if __name__ == '__main__':
    main(*sys.argv[1:3])
