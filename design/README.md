# Design

## Snuffler

- `snuffler-needs-you.png`: how he looks today, from the app's own renderer.
- `snuffler-hanging.html`: the web version he was ported from. Kept as a reference.
- `snuffler-explore.html`, `snuffler-profile.html`, `snuffler-3d.html`, `snuffler-real3d.html`: earlier explorations.
- `burrow-icon-*.svg`: reference drawings for the menu bar icon. `burrow-icon-poses-draft.png` shows its poses.

## States

Only "needs you" moves. The rest are menu bar icon poses. Spec 007 has the reasons.

| State | Icon | Snuffler |
|---|---|---|
| Nothing running | Empty burrow | Out of sight |
| Working | Digging | Out of sight |
| Needs you | Empty burrow with his rope | Drops, swings, then hangs with a sign |
| Finished | Peering out | Out of sight |
| Failed | Sheepish, with a sweat drop | Out of sight |

## Known design problems

- The icon poses are first drafts.
- Creatures must hide automatically during screen sharing.
