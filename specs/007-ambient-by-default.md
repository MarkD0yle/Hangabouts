# Spec 007: Ambient by default

**Status:** Draft. Decided with Mark on 2026-11-21. Not built. The icon poses need Mark's design before M1.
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
| **Poses must read at 26 × 19 pt** | Three states in a tiny icon. Subtle differences vanish at menu bar size. | Mark designs the poses. Each must be told apart in under a second. Check A1. |
| **What does Failed do?** | Spec 002 hangs him with a "!" sign. That's motion for a state you can't rush to fix, e.g. `rate_limit`. | **Recommend: ambient**, a sheepish pose in the burrow plus the reason on the card. **Mark to decide.** |
| **Blinking icon (Spec 004 change 7)** | A blink is repeated motion with nothing new to say. It breaks the rule. | **Recommend: don't build it.** **Mark to confirm.** |
| **Break-out may annoy** | A creature appearing on your screen is the loudest thing the app does. | Off by default. Once per Blocked. Only when the menu bar can't be seen. |
| **Questions at the end of a turn** | "Want me to apply this fix?" ends with `Stop`, so it shows as Finished, not Blocked. | Accepted for now. Reading the transcript to spot it is out of scope. |

## States and what you see

| State (highest across all sessions) | Burrow icon | Snuffler below the menu bar |
|---|---|---|
| Nothing running | **Empty:** the hole, nobody home | Hidden |
| Working | **Digging:** pose to be designed, e.g. eyes down, soil flecks at the lip | Hidden |
| Finished | **Waiting:** pose to be designed, e.g. snout and eyes up over the lip, looking out | Hidden |
| Failed | **Sheepish:** if Mark picks ambient. Otherwise as Spec 002 | Hidden (if ambient) |
| Blocked | The empty hole with the rope, as Spec 003 | **Hanging** with "?" sign, as today |

- **Priority:** Blocked > Failed > Finished > Working > Nothing. Same as Spec 002.
- **Pose changes are instant swaps.** No transition, no blink, no fade.
- **Several sessions:** the icon shows the highest state. The menu and card list the rest. No counts drawn on the icon.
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
- **Risk:** detecting "full screen" and "the screen you're facing" relies on window frames. If it's unreliable, show it on the frontmost window's screen whenever Blocked hits 10 minutes, and log it as a known issue.

## What this changes elsewhere

- **Spec 002 M5:** drop the Done badge. Replace it with the Finished pose from this spec. T11 becomes: "Turn finishes with no prompt. No hanging. Icon shows Waiting, cleared when you open the menu."
- **Spec 002 M5, Failed pose:** waits on the Failed decision above.
- **Spec 004 change 7:** not built, if Mark confirms.
- **`README.md`:** "The core idea" changes when this is built, not before. Spec 005 says sell only what's built.

## Milestones

Stop after each one so Mark can run it.

1. **M1 Icon poses:** Empty, Digging, Waiting (and Sheepish, if picked) drawn in `MenuBarIcon.swift`. Debug › Icon pose shows each one. Needs Mark's design first.
2. **M2 Wiring:** state drives the pose. Remove the Done badge. Finished clears as above.
3. **M3 Break-out:** the setting, the two "can't be seen" checks, the second panel.

## Checks (manual)

| # | Check | Pass |
|---|---|---|
| A1 | Debug › Icon pose, each pose, at a normal viewing distance | You can name the state in under a second |
| A2 | In `sandbox-002`, ask for something auto mode allows | Icon goes Digging, then Waiting. Snuffler never drops. Nothing moves |
| A3 | After A2, open the menu | Icon goes back to Empty |
| A4 | After A2, send another prompt | Icon goes Digging |
| A5 | Debug › Simulate Needs you | Drop, swing and sign as in Spec 002 T2 |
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
