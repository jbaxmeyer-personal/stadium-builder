# Vision and principles

**Read this before every change.** It holds what the game is meant to be and the
standing rules taken from every piece of feedback so far. CLAUDE.md is the short version;
this is the long one. When a note from the owner points at a rule here, fix the whole
class of problem, not just the example in the screenshot.

Owner: edit freely. Anything written in your words wins over anything I wrote.

---

## 1. The game in one paragraph

You get an empty plot in a town. You put down a pitch, then a stand, then another,
piece by piece, choosing everything about each piece: its shape, its size, how it's made,
how it looks. Matches are played and fans come, more each season if you build well. The
money lets you build bigger, the club climbs the divisions over 10-15 seasons, and the
ground grows from a rail round a field into something like Anfield, the Westfalenstadion
or the Vélodrome, but **yours**, unlike anyone else's. Every screenshot a player takes
should look different from every other player's.

**It should feel like** SimCity: relaxed, creative, always growing if you're sensible.
**It should look like** Cities: Skylines (the agreed target; SimCity 4 is the floor).
**It should build like** Lego where *you* choose and shape every brick, not a kit that's
90% done.

---

## 2. The standing rules

Each rule has the examples that taught it. If you're about to break one, stop.

### R1. The player builds it, not the game ("the snowman rule")
- Nothing is preset. A new game is a plot, a pitch (movable) and a road. Everything else
  is placed by the player.
- Placed things start **bare**: no name, no extras, no roof unless chosen. The player adds
  layers.
- Don't automate a choice that's fun to make. Gates are **placed objects**, not a slider.
  Floodlights are placed. Tunnels and press boxes are placed.
- **Exception: auto-place where hand-placing is tedious and the answer is obvious, then
  let the player move it to other valid spots.** Vomitories: auto-placed one per aisle,
  movable to any good slot. Use this pattern for any similar fiddly part.
- No "one-click presets" for whole stands. Choices yes, finished kits no.
- *Taught by:* preset pitch, dugouts and pavers; the gate slider; stand presets; stands
  arriving with names and colours on.

### R2. Everything you can see is editable
For every visible part, ask: can the player change its **colour** (full picker, not just
presets), **material/finish**, **size/height/depth**, **style/version**, and turn it
**on/off**? Lit at night? Lit from outside or glowing from inside? Flat paint or 3D with
depth (a slider)?
- *Taught by:* the grey concrete base band (asked many times, finally editable Dec 3);
  outer wall options only covering a strip; signs with no depth; corner flags with no
  options; Allianz skin colour; roof sizes; corner stand size and tier limits.
- When adding any new part, ship its options with it. When fixing one hard-coded part,
  search for **every other hard-coded material, colour and size** of the same kind and fix
  them too.

### R3. Everything comes in versions
Roofs, corners, facades, stairs (straight, switchback, spiral towers like San Siro),
floodlights, kiosks, signage, seats, goals, nets, flags, ad boards, dugouts, surroundings.
Draw from **world football**, not just England: Germany, Italy, Spain, France, South
America, Asia. Research properly. Don't stop at the cliché, like "a German sausage stand".

### R4. Build it the way real stadiums are built
Before modelling any structure, look at how real ones are built (photos, cross-sections).
The owner should not have to supply reference photos to correct basic anatomy. See §3.
- *Taught by:* vomitories (five rounds: too tall, huge square side walls, handrail at the
  wrong end, aisle through it, seats poking in, sticking out the back of the stand); end
  walls too tall and square; the concourse not being inside big stands; floodlights
  cutting into roofs; overlapping corner roofs; tight boxy corners (real grounds are set
  back, with sweeping corners).

### R5. No limits real life doesn't have; realistic numbers where it does
- No artificial caps. Walking to the ground is unlimited. Turnstile and transport capacities
  are real-world numbers, and the visuals match the numbers (a 600-fan car park shows
  hundreds of cars, not 6).
- The sim is **realistic, not punishing**: a sensible player always grows. At the
  extremes, the consequences are real: starve the squad and you stall; starve the stadium
  and the club outgrows it; overspend and you go broke.
- Real football structure: 20 teams, 38 matchdays, 3 up and 3 down at each of 4 levels,
  10-15 seasons to the top, midweek cups and continental nights.
- *Taught by:* the walk cap; promotion in 4 seasons; a 10-game season; points-to-promote;
  the board's wage offer always rising; a bot with artificial limits.

### R6. Tell the player what to build, with numbers
Every report answers "what should I build next, and where?" Break demand down by type
(seats by type, food, drink, toilets, merch, first aid, each transport mode, gates) and
show met and unmet. Add heat maps for where, and a link from any number to the screen
that explains it. Show what each object serves per match.

### R7. It must look good from the player's camera
- The target is Cities: Skylines. Natural, textured, well lit, not bright, plasticky or
  Lego-like. Lighting varies with weather and time of day. Haze sits at the edge of the
  map, not in the middle.
- Check from the angles and zoom a player actually uses, including close up. Look for
  pixelation, shimmer, z-fighting, overlaps, floating or buried objects, gaps at seams,
  things poking through other things.
- Anything thinner than a pixel at normal zoom (small lettering, bars, rails, rotor arms)
  fades out with distance (`_fade_fine`) instead of shimmering. Small 3D letters do this
  automatically.
- Don't call it good while anything in the shot is wrong (stray grass and fences in
  thumbnails; fans through seats; seats behind the front wall).
- Surroundings are natural, not "Stepford": varied, with hills, rivers and mixed
  buildings at real proportions, and roads that connect.
- Renders cost real money: use the cheap approach, and only as many shots as needed to
  see the change.

### R8. Keep the UI SimCity-like and out of the way
Icons are real 3D thumbnails of the object. Use drag and drop, 'i' buttons for help
rather than walls of tooltips, no wasted width, and a collapsible build menu. One home
per item (don't put floodlights in three menus). Editing never blanks the menu. The mouse
wheel never changes a slider. Selection hover works in every view. Matchday shows the
full stadium.

### R9. The stadium is the game; the team is context
No tactics, no transfers, no match sim beyond the result. Matchdays are the reward
moment: the crowd, flags, tifos, flares and noise. Team strength is shown vaguely
("Above average"), comes from a squad budget the board sets from sustainable income, and
includes luck.

### R10. Don't stop at "good enough"
- After every task, look again with a critical eye and list what's still wrong or
  missing, then keep going. Expect hundreds of items, not five.
- Never present one small next step as the last gap. Ask when something is genuinely
  the owner's call; otherwise decide and keep working.

---

## 3. Stadium anatomy: how real grounds are built

Use this as the reference, and add to it when research turns up more.

- **Small grounds** (lower leagues): open terraces or a small seated stand, walked up from
  the front or the back. Fans walk straight up, with **no vomitories**. The concourse is
  **outdoor** behind the stand (paving, kiosks, a toilet block). Grass banks are not
  stands. There's a rail round the pitch, slim floodlight poles, a turnstile hut and a
  clubhouse.
- **Big stands** (deep single tiers, or multi-tier): the back rows rise on a raked
  structure. **The concourse is inside/under the stand**, a building with the seating on
  top. Its depth is configurable and makes the building deeper. Fans reach the seats
  through **vomitories**, which are tunnels:
  - small, roughly one per aisle, beside the aisle (never with an aisle through them);
  - low, slanted side walls that follow the rake;
  - a handrail along the **back/top** edge, not where people come out;
  - no seats inside the opening.
- **Upper tiers** are set back and sit over extra ground, with their own concourse level.
  People reach them by stairs, switchback stairs, spiral towers, escalators, lifts or
  ramps.
- **End walls** of a stand are low and angled with the rake by default; full height is an
  option.
- **The outer wall** has a base course at the bottom (any finish, colour and height, or
  none), the facade above it, bands, glazing and entrances. Gates and turnstiles are
  built into or against it. All of it is editable.
- **Roofs** slope back so rain runs away from the pitch. Each roof has its own height
  and depth. Corners meet with angled lines, not overlaps. Floodlights mount on top of
  the roof or under its front edge, never through it.
- **Setback**: real stands sit back from the pitch, which leaves room for sweeping
  corners and ovals. Tight boxy corners are a lower-league look, not the only look.
- **Transport**: fans walk (no limit), drive (car parks, multi-storey, taxis, garages),
  take the bus, or take the subway or train. The mix shifts from walking in the lower
  leagues to travelling further at the top.

---

## 4. Definition of done (check every change against this)

1. **Real-world check:** does it match how real ones are built (§3)? Did I look at
   references first?
2. **Editability check (R2):** does every visible part have colour, finish, size, style
   and on/off where they make sense? Are help ('i') texts added?
3. **Same-class sweep:** did I fix every other place with the same problem?
4. **Player-camera check:** rendered from the player's view, close and far, in day and
   night if lighting is involved. No overlaps, gaps, pixelation or floating parts.
5. **Numbers check:** realistic, with no artificial caps. Does the report explain it?
   Did the autoplay bot still grow?
6. **Old saves still load;** tests pass; committed and pushed to `main`.
7. **Feedback log updated** (§5).

---

## 5. Feedback log, by theme

Repeats are marked ×N. A repeat means the rule wasn't applied widely enough.

**Player builds it / no presets** (×5 or more): stands arrive bare; no stand presets;
gates are placed; the plot starts empty; the player builds roads, paths and car-park
access; the pitch is placed (and movable, with a warning showing which stands would go).

**Editability** (×6 or more): wall textures and colours (any colour, full picker); sign
depth, lighting and size; corner flags; goals and nets; pitch grass type and mowing
pattern; roof sizes; corner radius; setback; the base band (Dec 3: colour, finish,
height; columns, fins, stair towers, gate piers and huts now follow the paint too); whole-wall finishes,
not one strip; concourse paving per stand; custom text signs on skins; uploaded crests.

**Concourse inside big stands** (×3): Nov 25 "If the stadium is big enough the concourse
is actually inside/under the stands, yes?"; Dec 3 (twice). Now it is inside, deeper and
configurable. Keep checking that big stands look like buildings.

**Vomitories and stand anatomy** (×6): see §3. Also: no vomitories on small stands; end
walls low and angled.

**Corners** (×4): seams and gaps where stands meet; overlapping roofs; corner roofs only
in one style (every roof style should come curved too); corners able to be multi-tier and
big.

**Graphics** (×8 or more): the Cities: Skylines bar; grass that looks like plastic
(pitch and outside); trees; Lego look; textures; lighting too bright; haze; terrain
variety; roads following the ground; bridge high enough for boats; fans that look the
same inside and outside the ground; pixelation on the turnstiles (Dec 3: fine detail and
small letters now fade with distance).

**Realism of numbers** (×5): league structure; season length; growth pace; board wages;
transport by division; turnstile throughput; no walk cap (Dec 3).

**Reports** (×3): what fans wanted and whether they got it; heat maps; seats by type
(Dec 3); what each object serves per match.

**UI** (×6): menu width, collapse, duplicates, thumbnails, mouse wheel, hover, menu
blanking, the matchday view.

**Work style** (×4): don't stop; long lists; critical eye; ask questions when
needed; don't treat a note as one checkbox.

---

## 6. Open questions for the owner

Answer any you like, in your own words, right here.

1. **A typical hour:** when you picture the finished game, what is an hour of playing
   like? What are you doing, and what do you feel at the best moment?
2. **Other games:** besides Cities: Skylines (looks) and SimCity (feel), which games
   should we take from, and what exactly? (Planet Coaster's freeform building? Two Point's
   charm? Football Manager's stadium screen?)
3. **Realism:** should a skilled player be able to build a near-exact copy of a real
   ground, or is "clearly inspired by it" enough?
4. **Priorities for the next month:** looks, the depth of the building tools, or the
   management and report loop? Put them in order.
5. **Freeform building:** stands are on a grid with fixed sides today. How far should
   free-form go: any angle, any curve, stands that aren't parallel to the pitch?
6. **v1 release:** what does "shippable" mean to you? Steam? A friends-and-family build?
   What has to be in it?
7. **Your biggest annoyance right now**, other than having to repeat yourself.
