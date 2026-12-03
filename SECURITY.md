# Security

Reviewed against "Understanding the (In)Security of Vibe-Coded Applications" (arXiv 2606.23130), which audited 200 public apps built with Claude Code and Lovable: 91% had at least one vulnerability, mostly broken access control, injection and authentication failures.

## Done in the demo

| Common failure | What GymGen does |
|---|---|
| Permissions enforced only by hiding buttons | `AppState._denied` guards shared writes; `test/security_test.dart` tries each owner action as a member and as a trainer |
| One gym reading or changing another's data | Views and writes are limited to the current gym, with tests |
| Demo shortcuts left in the real product | Role switch, sample data and fake payments need `DEMO=true`; the default is off |
| Unlimited or disguised input | `clean()` limits length and removes control and text-direction characters |
| Secrets in the project | None used. The signing key is in `~/.gymgen-signing`. The build scans for secrets |
| Vulnerable packages | Versions are locked and checked against OSV on every build |
| Data leaking from the phone | Backup and transfer off, unencrypted traffic off, no device permissions, no member data in logs |
| Security left for later | `tool/build_demo.sh` stops if analysis, tests, secret scan or package check fails |

## What the demo cannot protect

Anything on a phone can be changed by its owner. These are safe only when a server enforces them, so none of them is real protection yet: roles, fee status, check-ins, gym status, league scores. Demo data is stored unencrypted in the app's private storage. Do not enter real members.

## Must be true before real members use it

- [ ] Phone sign-in with one-time codes, limited attempts, and tokens kept in Android's secure storage
- [ ] Role and gym come from the server, never from the app
- [ ] Row-level security on **every** table, denied by default, with tests that sign in as another gym, another member and nobody
- [ ] Only the admin website can change gym status, products and prices
- [ ] Payment amounts are set by the server and confirmed by signed payment-provider webhooks, each processed once
- [ ] Check-in codes are signed by the server, expire in about 30 seconds and work once per person per day
- [ ] Join codes can be replaced, and guessing them is rate-limited
- [ ] Rate limits on sign-in, join, chat and broadcast
- [ ] Service keys exist only on the server; none in the app or in git
- [ ] Privacy notice, consent, data export and account deletion; minors need a parent's consent. Get legal advice on India's data protection law
- [ ] Independent security test before the Play Store

## The signing key

`~/.gymgen-signing` holds the key that proves updates come from you. Back up the folder somewhere private. If it is lost, installed copies cannot be updated.
