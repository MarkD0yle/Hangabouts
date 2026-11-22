# Spec 007: Ambient by default

**Status:** In progress (built, checks not run). M1 to M3 built on 2026-11-21. Mark hasn't run checks A1 to A9 or the glance test.
**Decided 2026-11-21:** Failed is ambient. The blinking icon isn't built. Claude Code drew first-draft poses; Mark may redesign them.
**Owner:** Mark (product and design), Claude Code (build)
**Depends on:** Spec 002 (events and states), Spec 003 (burrow icon), Spec 006 (Metal drawing). The hook server, card and drop stay as they are.
**Changes:** Spec 002 M5 (the Done badge and the Failed pose) and Spec 004 change 7 (the blinking icon). See "What this changes elsewhere".

## The problem

- **Auto mode is Claude Code's default.** It approves most tool calls itself. `PermissionRequest` rarely fires, so Snuffler rarely drops.
- **The common "your turn" is a finished turn**, not a blocked one. Claude ends the turn and waits for your next message.
- **Today a finished turn shows as a small blue dot.** That's easy to miss, which is the problem Hangabouts exists to fix.
- **Moving on every finished turn would be worse.** It happens after every turn. Snuffler would become the nagging notification he was meant to replace.

## The decision

Snuffler is an ambient display, not a notifier.

- **Working and Finished are poses only.** The burrow icon changes pose. Nothing animates, slides or swings.
- **Blocked is the only state allowed to move.** It keeps today's drop, swing and nudges. It's rare in auto mode, so it stays meaningful.
- **Break-out is optional and off by default.** If Blocked goes unseen, Snuffler may appear once where you're looking. See "Break-out".

The rule becomes: **if he moved, you're needed. Otherwise, glance when you like.**

## Risks and open questions

| Risk | Why it matters | Where it stands |
|---|---|---|
| **Ambient only works if you look** | Full-screen apps hide the menu bar. A second monitor may have the menu bar you're not facing. | Break-out covers Blocked. Finished is allowed to be missed. The glance test measures how often. |
| **Pose changes are easy to miss** | Peripheral vision notices motion, not a still change. | Accepted for Working and Finished. That's the point: they shouldn't pull your eye. |
| **Poses must read at 26 × 19 pt** | Three states in a tiny icon. Subtle differences vanish at menu bar size. | First drafts built in `MenuBarIcon.swift`. Sheepish redrawn after Mark found it too like Waiting. Check A1. **Mark to redesign if needed.** |
| **What does Failed do?** | Spec 002 hangs him with a "!" sign. That's motion for a state you can't rush to fix, e.g. `rate_limit`. | **Decided: ambient.** Sheepish pose in the burrow. The reason shows in the menu's session list, since there's no card without a drop. |
| **Blinking icon (Spec 004 change 7)** | A blink is repeated motion with nothing new to say. It breaks the rule. | **Decided: not built.** |
| **Break-out may annoy** | A creature appearing on your screen is the loudest thing the app does. | Off by default. Once per Blocked. Only when the menu bar can't be seen. |
| **Questions at the end of a turn** | "Want me to apply this fix?" ends with `Stop`, so it shows as Finished, not Blocked. | Accepted for now. Reading the transcript to spot it is out of scope. |

## States and what you see

| State (highest across all sessions) | Burrow icon | Snuffler below the menu bar |
|---|---|---|
| Nothing running | **Empty:** the hole, nobody home | Hidden |
| Working | **Digging:** squinting eyes looking down, soil thrown up | Hidden |
| Finished | **Waiting:** eyes wide and looking out, snout over the lip | Hidden |
| Failed | **Sheepish:** eyes squeezed shut, snout hidden, big blue sweat drop. No white eyes or snout, so it can't be mistaken for Waiting | Hidden. Reason in the menu |
| Blocked | The empty hole with the rope, as Spec 003 | **Hanging** with "?" sign, as today |

- **Priority:** Blocked > Failed > Finished > Working > Nothing. Same as Spec 002.
- **Pose changes are instant swaps.** No transition, no blink, no fade.
- **Several sessions:** the icon shows the highest state. The menu and card list the rest. No counts drawn on the icon.
- **While Snuffler is hidden for 10 minutes or broken out:** a session that needs you shows as Waiting on the icon.
- **Debug menu:** Simulate Failed, Simulate Done, Simulate Working, and Icon pose (Automatic or one pose) to check each one.
- **Reduce motion:** no change needed for Working, Finished and Failed. Blocked follows Spec 002 (T8).

### Event mapping

Spec 002's table is unchanged. Only the names change:

- **Needs you** is now called **Blocked** in this spec. The code and menus may keep "Needs you".
- **Done** is now called **Finished**.

### How Finished clears

- The next `UserPromptSubmit` for that session. You've replied.
- Opening the menu. Same as the Done badge today.
- `SessionEnd`.

## Break-out (optional, off by default)

- **Setting:** menu › "If I miss a block, show Snuffler on my screen". Off by default. Saved between launches.
- **When:** Blocked for 10 minutes, unanswered, and the menu bar can't be seen. That means either:
  - the app in front is full screen, or
  - the screen with the frontmost window isn't the screen with the icon.
- **What:** one small Snuffler hangs from the top edge of that screen, centred, the same size as the menu bar one. Same drop, same "?" sign, same card on click.
- **Once per Blocked.** It never comes back for the same block. It leaves when Blocked clears.
- **Never steals focus.** Same panel rules as Spec 002 (T14).
- **How it decides (built):** `ScreenWatch.swift` finds the front window of the app in front, from window bounds. No Screen Recording permission needed. Full screen means the window fills its screen. After 10 minutes it looks every 5 s until the menu bar can't be seen, then breaks out once.
- **How it moves (built):** the same Snuffler climbs from under the icon and drops from the top of the other screen. The icon shows Waiting meanwhile. When the block clears he climbs, and next time hangs under the icon again.
- **Debug:** Debug › Short break-out timer (20 s). From a terminal: `--short-break-out`, and `--break-out-anywhere` to act as if the menu bar can't be seen.
- **Risk:** detecting "full screen" and "the screen you're facing" relies on window frames. A window zoomed to exactly the screen size counts as full screen. If it's unreliable, log it as a known issue.

## What this changes elsewhere

- **Spec 002 M5:** drop the Done badge. Replace it with the Finished pose from this spec. T11 becomes: "Turn finishes with no prompt. No hanging. Icon shows Waiting, cleared when you open the menu."
- **Spec 002 M5, Failed pose:** done here, as the ambient Sheepish pose. T10 changes to match.
- **Spec 002, escalation nudges (M5):** still not built. Blocked has the drop only.
- **Spec 004 change 7:** not built.
- **`README.md`:** "The core idea" updated to match.

## Milestones

Stop after each one so Mark can run it.

Built together on 2026-11-21, at Mark's request.

1. **M1 Icon poses (built):** Empty, Digging, Waiting and Sheepish drawn in `MenuBarIcon.swift`. Debug › Icon pose shows each one.
2. **M2 Wiring (built):** state drives the pose. Failed no longer drops. Finished clears as above. The Done badge was never built, so there was nothing to remove.
3. **M3 Break-out (built):** the setting, the two "can't be seen" checks, and the drop on the other screen. It moves the one panel rather than adding a second.

Checked from a terminal with hand-made hook events: each state gives the right pose, Failed doesn't drop, break-out waits while the menu bar is in view, and a forced break-out climbs, drops on the other screen and climbs home when the block clears. Not checked on screen.

## Checks (manual)

| # | Check | Pass |
|---|---|---|
| A1 | Debug › Icon pose, each pose, at a normal viewing distance | You can name the state in under a second |
| A2 | In `sandbox-002`, ask for something auto mode allows | Icon goes Digging, then Waiting. Snuffler never drops. Nothing moves |
| A3 | After A2, open the menu | Icon goes back to Empty |
| A4 | After A2, send another prompt | Icon goes Digging |
| A5 | Debug › Simulate Needs you | Drop, swing and sign as in Spec 002 T2 |
| A5b | Debug › Simulate Failed | Icon goes Sheepish. No drop. The menu shows the reason |
| A6 | Two sessions: one Working, one Finished | Icon shows Waiting |
| A7 | Break-out on, short timers on, full-screen app in front, Simulate Needs you | Snuffler appears on the full-screen screen once, at the short timer |
| A8 | Same as A7 with break-out off | Nothing appears on that screen |
| A9 | A7 while typing in the full-screen app | Typing isn't interrupted |

## The glance test

Run after M2, for one week, break-out off.

- Use the hooks in your user settings, so real work is covered.
- **Note each time you missed a Finished or Blocked session** that mattered. Note where you were: full screen, other monitor, away.
- **Note each time Snuffler annoyed you.**
- **Pass:** you missed fewer than one Blocked session a day, and nothing annoyed you.
- **If Blocked misses come from full screen or another monitor:** turn break-out on and run another week.

## Not in this spec

- Reading the transcript to spot questions at the end of a turn.
- Sound.
- New creature poses below the menu bar. Only the icon changes.
- Changing the drop, swing or nudges.
