# CLAUDE.md

Guidance for Claude Code working in this repo.

## What this project is

Hangabouts: animated creatures in the macOS menu bar that show the status of AI agents. Read `README.md` first.

## Current phase

Each spec's header holds its true state. `README.md` has the summary table. Update both, and this section, in the same pull request when a milestone merges.

- **Spec 001** (`specs/001-hook-reliability.md`): tests whether Claude Code hook events are reliable. The human runs it. Ready to run.
- **Spec 002** (`specs/002-test-hangabout.md`): build the test app in `app/`. You build it, milestone by milestone (M1 to M5). Stop after each milestone so the human can run it. M1 to M4 are merged. M5, polish for the test, is next.
- **Spec 003** (`specs/003-snuffler-character.md`): Snuffler as a 3D character with a burrow icon. Built and merged. The human hasn't run its checks yet.
- **Spec 004** (`specs/004-snuffler-motion-and-fur.md`): physics swing, fur, messy burrow, rope. Built, except the blinking icon. That waits on the human's decision. Don't build it until asked.
- **Spec 005** (`specs/005-readme.md`): what `README.md` must hold. Follow it when you edit the README.
- **Spec 006** (`specs/006-snuffler-metal.md`): Snuffler drawn by Metal instead of a web page. No WebKit in the app. Built and merged, M1 to M5. The human hasn't run its on-screen checks yet. `app/scripts/compare-renderers/` and `app/scripts/compare-motion/run.sh` check the Metal version against the old page.
- **Spec 007** (`specs/007-ambient-by-default.md`): Snuffler as an ambient display. Working and Finished are icon poses only; only Blocked moves. Draft. It changes Spec 002 M5 (no Done badge) and Spec 004 change 7. Don't build M5's Done badge or the blinking icon until Mark settles its open questions.

When building Spec 002:
- `KICKOFF.md` and `KICKOFF-M2.md` are the briefs for M1 and M2, both built. Read them for the known traps, not for what to build next.
- Read the whole spec first.
- Snuffler is drawn by Metal: `app/Resources/snuffler.metal` (his look) and `app/Sources/Hangabouts/SnufflerMotion.swift` (his motion). Don't edit his look; that's a design change.
- `design/snuffler-hanging.html` is the old web page he was ported from. It is a reference, not part of the app.
- No third-party dependencies.
- The human runs the app on macOS; you may be on another platform. Make sure `scripts/bundle.sh` gives clear errors.

## How the test is split

- **The human runs the scenarios.** Most of them depend on window focus (switching apps, minimising, second monitor). You can't do that from here.
- **You can help with:**
  - starting the listener: `npm run listen`
  - tagging scenarios: `npm run mark -- <id>`
  - analysing: `npm run analyze`
  - writing `results/run-<date>.md` from the analysis, using `results/TEMPLATE.md`
  - proposing the Go / Stop decision against the spec's pass criteria

## Rules

- Don't edit `sandbox/.claude/settings.json` during a test run. It changes what's being measured.
- Never commit `logs/`. Hook payloads contain paths and tool inputs.
- Keep the harness dependency-free (Node 18+ built-ins only).
- The listener and the app's hook server must only bind to `127.0.0.1`.
- When the listener or the app answers a hook, it returns `{}`. Never return a decision. For `PermissionRequest` that would approve or deny prompts and spoil the test.

## Writing style for docs in this repo

Short sentences. Bullet points. Lead with problems and risks, then the plan.
