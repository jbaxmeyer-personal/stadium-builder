# Plan: working through the playtest notes

Source: `feedback/Stadium builder notes.pdf` (8 pages). Every point in the notes is listed
below under the phase that fixes it. Top priority, as the notes say: **UI/UX and usability**,
so the game can be playtested without a headache. Bugs that crash or block play come first
because they get in the way of everything else.

Each phase ends with screenshots of the result and a short playtest checklist.

---

## Phase 0: stop the bleeding (crashes and plain bugs) ✅ done

Small, separate fixes that make the current game playable while the big UI work happens.

| # | Problem (from the notes) | Cause (checked in the code) | Fix | Status |
|---|---|---|---|---|
| 0.1 | Setting a custom colour crashes the game; no confirm button | The picker's popup closes, the screen rebuilds and frees the picker while it is still closing | One shared colour dialog with **OK / Cancel**; apply on OK; rebuild only after the dialog is gone | ✅ |
| 0.2 | Scrolling a menu also zooms the camera | The camera reads the wheel even when the mouse is over a panel | The wheel only zooms when the mouse is over the world | ✅ |
| 0.3 | Menus too tall, can't scroll, clicking jumps to another spot | Panels have no max height; rebuilding the panel resets its scroll | Panels capped to the screen and scroll; the scroll position is kept after a click | ✅ |
| 0.4 | Floating hover text sits on top of the menus | The hover tip follows the mouse everywhere | No world hover tip while over a menu; tips move to a fixed status line (see 1.6) | ✅ |
| 0.5 | Seat lettering still reads backwards | Text is laid out in the wrong direction for some sides | Lay letters out left-to-right as seen from the pitch, all four sides and corners | ✅ |
| 0.6 | Floodlight "light" is big at the lamp, small at the pitch | The beam cone is modelled upside down | Narrow at the lamp, wide at the pitch, and much fainter | ✅ |
| 0.7 | Named gates "cover a million fans" | The data file says 1,000,000,000 | Real coverage (a few thousand) and honest text | ✅ |
| 0.8 | Stand fronts (the base facing the pitch) flicker when the camera moves, all four sides | Two faces in the same place (z-fighting) | Remove the duplicate face / offset it | ✅ |
| 0.9 | Adding a row deletes buildings around the stadium | Anything under the new footprint is silently removed | Buildings in the way are moved back out of the way; if there's no room, say so before anything happens (with 1.4 it shows in the plan) | ✅ |
| 0.10 | Gates not visible on a one-tier stand; on two tiers they float above tier 1 | Gate height uses the wrong tier's base | Gates stand on the ground at the outer wall, for any number of tiers | ✅ |
| 0.11 | Corner roofs break when the side stands have different roof types (or none) | The corner roof assumes its neighbours match | The corner takes its own roof and meets each neighbour cleanly; no overlaps in the corners of four-sided grounds | ✅ |
| 0.12 | River bridge floats, no ramps, no road, no markings, no cars | It's a lone box | A proper road bridge joined to the street grid at both ends, with markings and traffic (or no bridge where no street crosses) | ✅ |
| 0.13 | Birds aren't realistic and get in the way | — | Remove them | ✅ |
| 0.14 | Twelve "QUEUES TOO LONG" labels piled on top of each other | One label per facility | One marker per problem area, only when the report is open (see 3.2) | ✅ |
| 0.15 | Board objectives are only seen at the end of the season | They're tucked in the league window | Shown all season in the club panel / top bar, with progress | ✅ |
| 0.16 | Need infinite money to try things out | — | **Sandbox** setting (huge money, everything unlocked); can be removed later | ✅ |

---

## Phase 1: UI/UX overhaul (the top priority) ✅ done (a few loose ends 🟡)

The notes count six menus on screen at once (top bar, left rail, right card, build bar, second
bottom bar, tooltips), all overlapping, with uneven rows, widths and spacing. The goal is one
calm screen with one place for menus.

### 1.1 Two modes: **Build** and **Matchday**
**Status:** ✅

- **Build mode:** only what building needs. The top bar shows the crest and name, money, fans,
  seats and mood. No league standings, no match panels.
- **Matchday mode:** all build UI hidden. The stadium to enjoy, a **Play match** button, the
  next fixture, and access to the table, finances and club.
- A clear toggle between the two. Playing a match switches to Matchday; after the results
  you choose "Back to building" or "Next match".

### 1.2 One menu area that drills down
**Status:** ✅

- **One panel** on one side replaces the dock, the tray, the second bar and the stand card.
- It drills down: **Categories** (Stands, Bowl gear, Concourse, Transport, Roads & paths,
  Landscaping, Around, Land, Looks) → **items** → the **selected thing's settings**, with a
  back arrow and a breadcrumb ("Build › Stands › North stand").
- The left rail's tools (undo/redo, zoom, rotate, home) shrink to a small cluster in a
  corner; the layer switch (Stadium / Concourse / Underground) becomes three tabs at the top
  of the panel.

### 1.3 One layout system for every control
**Status:** 🟡 rows, widths, help lines and dropdowns done; dropdowns have no small preview yet

- One row component everywhere: **label | control | value**, the same height, widths and
  spacing.
- Long option lists (roof type, facade, seat style, fonts…) become **dropdowns** with a small
  preview, not walls of buttons.
- Every setting gets a one-line plain-language explanation that shows while it's being
  changed, e.g. "**Rake**: how steep the seating is. Steeper = better view and louder, too steep
  scares some fans."
- Sections fold, and the panel scrolls (from 0.3).

### 1.4 Plan, then confirm (no instant spending)
**Status:** 🟡 plan list, total, over-budget, Confirm/Cancel done; planned changes are drawn built, not as ghosts

- While building, changes are a **plan**: drawn as ghosts on the ground, nothing paid yet.
- The panel keeps a running list: "North stand +2 rows £84k, Kiosk ×3 £27k … Total £214k".
- **Confirm** pays and builds. **Cancel** throws the plan away. If the plan costs more than
  you have, it says by how much ("£38k over budget: remove something") and Confirm waits.
- Removing things in a plan shows the refund in the same list (no separate demolition-refund
  bookkeeping on screen).
- This is also the hook for construction time later (parked for now).

### 1.5 SimCity-style drag-to-build stands
**Status:** ✅ (drag was already in; shortening added)

- Click beside the pitch and drag a rectangle: **length along the pitch × depth**. That makes
  a one-tier stand. Rows and tiers are then added in the panel.
- Stands can be **shortened** as well as extended (drag an end, or − Length).

### 1.6 Tooltips and hover info
**Status:** ✅

- Tooltips appear after a short delay and never sit on top of a panel.
- What's under the mouse in the world ("Seated stand · 1,336 / 1,350 · click to edit") goes
  in a fixed status line at the bottom, not floating text.

### 1.7 View options (Sims-style)
**Status:** 🟡 roofs off, walls down, hide town done; stand labels on/off not yet (walk times instead)

- Buttons for: **Roofs off**, **Walls down / cutaway**, **Hide surroundings** (the town,
  trees and traffic, for focus and speed), and stand labels on/off. Views only: nothing is
  removed from the stadium.

### 1.8 A proper Finances screen
**Status:** ✅ ledger with trends, all levers, one live forecast of what your changes do (not one per lever)

- A main screen (full window), like a spreadsheet: income and costs per line, per match and
  per season, with trends.
- All the money levers in one place (ticket prices per stand type, kiosk prices, staff,
  season tickets, sponsors), each showing what it is doing ("+£12k a match, −2 mood").

### 1.9 Wages
**Status:** ✅ pre-season board meeting

- No more per-match wage slider. The squad budget becomes a **club decision made once per
  season** (see Question 3).

---

## Phase 2: building model and stands ✅ done (a few loose ends 🟡)

### 2.1 Floodlights are the player's to buy and place
**Status:** ✅ masts placed by hand (4 styles) or a full set bought in Looks; roof lights are part of the set, not a per-stand option

- A new ground has **no floodlights**. Building a stand never adds them.
- Floodlights become placeable pieces: masts and pylons you put down yourself, or lights
  fitted to a stand's roof as an option you buy.
- Without lights, evening kick-offs move to the afternoon (or lose fans). Lights are worth
  buying, never forced.

### 2.2 One standard stand
**Status:** ✅ seating per tier; grass banks dropped altogether (old ones load as terraces)

- Instead of six stand types that don't fit together, there is **one Stand** building.
  Each tier has a **seating** choice: terrace, safe standing, seats, family, premium.
- Every stand is built the same way (shell, concourse, roof), so they match across the
  ground and meet cleanly at the corners.
- Old saves convert automatically (each old stand type becomes the matching seating).
- **Grass bank:** either a real sloped earth bank (a hill you stand on) or dropped
  (see Question 4).

### 2.3 Rows and seats
**Status:** ✅ three risers per tile, one row of seats each; + Row adds one row

- Today one "row" in the menu is one ground tile, drawn as one big step with three lines of
  seats on it. That is the "steps of banks of chairs" look and the gaps the notes describe.
- Fix: the seating is drawn as a smooth rake of **individual risers, one row of seats on
  each**, so there are no big steps and no gaps.
- **"+ Row" should add one real row of seats** (see Question 2).

### 2.4 Clearer shape controls
**Status:** 🟡 help lines and live preview done; the front-height shading not checked yet

- Rake and front height explained (1.3) and shown changing live. Front height loses the
  odd shading.

### 2.5 Rotating buildings
**Status:** ✅ outside and concourse buildings, R / Shift+wheel before placing (underground items don't turn)

- Every building can be rotated, concourse buildings (toilets, food, bars) included.
- **Rotate before placing**: R or the wheel+Shift turns the ghost before you put it down.

### 2.6 Expansion moves things, never deletes them
**Status:** ✅ buildings move out of the way and the plan lists them

- Growing a stand pushes the buildings in its way back (and the plan shows where they go),
  or the plan says it can't fit.

---

## Phase 3: matchday flow and reports ✅ done (not yet seen in a render 🟡)

### 3.1 A match with a beginning and an end (short, skippable)
**Status:** ✅ built and tested in code; not yet seen in a render

- **Play match** → a few varied shots of fans arriving and the ground filling (different
  angles each time) → teams walk out → the match plays as a quick ticker with the crowd
  reacting to goals → full time → **results page** → "Back to building" / "Next match".
- Short (around 20 seconds) and skippable with one click. No long cutscenes.

### 3.2 A report that says what went well and what didn't, and where
**Status:** ✅ five sections, Show me flies there, selects the stand and turns markers on

- After each home match, a report with sections: **Getting in** (gates, queues, late fans),
  **Half-time** (food, bars, toilets), **Getting home** (transport), **Money**, **Mood**.
- Each problem names the place ("North stand food kiosks: 1,200 fans gave up queueing") and
  a button flies the camera there and highlights it. Markers in the world show only from
  the report.

---

## Order of work (all four phases done)

1. **Phase 0** (all of it). Small, independent fixes; each tested and pushed on its own.
2. **Phase 1** in this order: 1.1 modes → 1.2 one panel → 1.3 layout system → 1.6 tooltips →
   1.4 plan & confirm → 1.5 drag-to-build → 1.7 views → 1.8 finances → 1.9 wages.
   The panel and layout system are the foundation; everything after builds on them.
3. **Phase 2**: 2.1 floodlights → 2.5 rotation → 2.6 expansion → 2.3 rows → 2.2 standard stand
   → 2.4 shape controls.
4. **Phase 3**: 3.2 report → 3.1 match flow.

Throughout: screenshots after every visible change, tests kept passing, saves kept loading.

---

## Questions to settle before the big pieces

1. **Plan & confirm (1.4):** should cosmetic changes (colours, signs, looks) also wait for
   Confirm, or stay instant and free? *Recommended: instant and free; only things that cost
   money go in the plan.*
2. **Rows (2.3):** should "+ Row" add one real row of seats? *Recommended: yes.* Depth is
   then counted in seat rows (three to a ground tile), so the footprint grows by a tile
   every three rows and capacities stay as they are now.
3. **Wages (1.9):** what replaces the slider? *Recommended: a short pre-season "board meeting"
   between seasons where you set the squad budget for the year (with the board's targets);
   it stays fixed during the season.*
4. **One standard stand (2.2):** merge the stand types into one stand with a seating choice
   per tier? And the grass bank: a real earth bank, or drop it? *Recommended: merge; turn the
   bank into a real sloped earth bank.*

---

## Status

- **Phase 0:** done. Gates stand on the ground at any number of tiers; corner roofs meet
  neighbours with different roofs (or none); the river bridge is a road bridge joined to
  the streets; seat lettering reads left to right.
- **Phase 1:** done (on main). The panel's drag-to-build rectangle (1.5) was already how
  stands are built; shortening was added.
- **Phase 2:** done. Notes on the choices made:
  - 2.1: masts are placed by hand (four styles, two or more light the ground) or bought
    as a full set in Looks; old saves keep the lights they had. Unlit evening fixtures
    are played on a weekday afternoon with 15% fewer fans wanting to come.
  - 2.2: one Stand item; the seating new stands get is chosen under it, and each tier's
    seating is changed on the card (paid like any change). Old saves load as they were.
  - 2.3: every tile row is three risers with a row of seats on each; "+ Row" adds one
    row; a part-filled back tile leaves a walkway at the top.
  - Grass banks were dropped altogether (old saves load them as terraces).
- **Phase 3:** done. The report has five sections with Show me buttons; a home match is
  about 20 seconds (three arrival shots, the walk-out, a 90-minute ticker) and one click
  skips to full time.
