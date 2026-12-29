# Changelog

Versions are numbered [MAJOR.MINOR.PATCH](https://semver.org): PATCH fixes things, MINOR adds things, MAJOR changes
something you have to act on when updating. Each version is a tag and a
[release](https://github.com/teemusaila/Tikka/releases) with a download.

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
