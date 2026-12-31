# CLAUDE.md

Guidance for Claude Code working in this repo.

## What this project is

Hangabouts: animated creatures in the macOS menu bar that show the status of AI agents. Read `README.md` first.

## Where things stand

- Each spec's header holds its true state. `README.md` has the summary table. Update both in the same pull request when a milestone merges.
- Next up: Spec 001's scenarios A3 and A4, which need real windows. Then Spec 002 M5.
- Follow `specs/005-readme.md` when you edit the README.

## Working on the app

- Read the whole spec first. Build one milestone, then stop so Mark can run it.
- Snuffler is drawn by Metal: `app/Resources/snuffler.metal` (his look) and `app/Sources/Hangabouts/SnufflerMotion.swift` (his motion). Don't edit his look; that's a design change.
- `design/snuffler-hanging.html` is the old web page he was ported from. It is a reference, not part of the app. `app/scripts/compare-renderers/` and `app/scripts/compare-motion/run.sh` check the Metal version against it.
- No third-party dependencies.
- App resources are copied by `scripts/bundle.sh`. Load them with `Bundle.main`, never `Bundle.module`, which crashes in a hand-built `.app`.
- For M5's global shortcut, use Carbon's `RegisterEventHotKey`. `NSEvent` global monitors need Accessibility permission.
- The app only builds on macOS. Make sure `scripts/bundle.sh` gives clear errors elsewhere.

## How the test is split

- **Mark runs the scenarios.** Most of them depend on window focus (switching apps, minimising, second monitor). You can't do that from here.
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
