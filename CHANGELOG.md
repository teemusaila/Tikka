# Changelog

Versions are numbered [MAJOR.MINOR.PATCH](https://semver.org): PATCH fixes things, MINOR adds things, MAJOR changes
something you have to act on when updating. Each version is a tag and a
[release](https://github.com/teemusaila/Tikka/releases) with a download.

## 1.2.1 (2027-01-01)

- Correcting a dart: the outer bull (25) and the bullseye (50) have their own buttons. The single *Bull* button gave 25
  unless *Double* was chosen first.
- A dart typed in because the cameras missed it keeps its place when later darts are detected. Before, they changed places,
  which could turn a finish into a bust and gave wrong results in games where the order counts.
- A dart typed in by mistake can be removed: tap it and choose *Remove dart*.
- Bob's 27: a tie plays extra rounds on the bull. Before, the player listed first won.

To update, run `deploy.sh` again.

## 1.2.0 (2026-12-29)

- Tikka Vision, Tikka's own camera scorer, can be installed next to Autodarts: `INSTALL_TIKKA_VISION=yes`. You switch
  between them with `board-engine`; see the README. It has been tested on one board with three cameras.
- Running `deploy.sh` again keeps your choice of board program: it no longer starts Autodarts or points the lights back at
  it while Tikka Vision is in use.

To update, run `deploy.sh` again. To get Tikka Vision, first add `INSTALL_TIKKA_VISION=yes` to your `config.env`.

## 1.1.0 (2026-12-29)

- After a restart no game starts until the cameras have been calibrated. The scoreboard says so and starts your game by
  itself afterwards; after 7 minutes games are allowed in any case.
- The weekly backup also holds the sign-ins, the light plug's settings and the Tailscale identity, and is checked before
  it replaces an older one. Backups contain passwords and keys: keep copies private.

To update, run `deploy.sh` again.

## 1.0.0 (2026-12-29)

The first numbered version. In it:

- Autodarts on Alpine Linux for the Raspberry Pi 4 and 5, with optional tuning.
- The scoreboard: X01, Cricket and 14 more games, legs and sets, throw tips, score caller, tap-to-correct, undo, TV and
  phone layouts, users with passwords and a game lock.
- Optional: lights on a Wi-Fi plug, public read-only view, internet access through Tailscale, weekly backups, watchdog.
- Calibration with the lights on at every start, and a health check that recovers services, cameras and missing packages.

Changes since the last update in November:

- The health check also installs packages that are missing after a restart, and makes up for a missed calibration.
- Calibrating never stops a game that is being played.
- The lights are switched on for certain before calibrating.

## Before 1.0.0

- 2026-11-20: iPhone and Safari fixes; lights come on when a game starts.
- 2026-11-15: renamed to Tikka, with the woodpecker logo and colours.
- 2026-10-26: Tactics, Mickey Mouse, Baseball, Golf, Fives, Follow the Leader, Scram, checkout drill and sets; Settings
  page; health check with camera recovery; calibration at start; cross-site request protection.
- 2026-10-12: sign-in, HTTPS redirect, throw tips, screen stays on during a game.
- 2026-10-10: first version.
