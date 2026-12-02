# Recreation challenge: famous grounds built with the game's own tools

Each ground was built only with what a player can do (stands, tiers, shapes,
roofs, paint, signs, corners, floodlights, crowd culture, pieces). No special
code. Round 1 graded from memory; round 2 puts a real photo (Wikimedia Commons,
CC BY-SA, used here only as a reference for comparison) next to our v1 and v2
builds, camera matched to the photo. Screenshots: `docs/recreation/`, side by
sides: `docs/recreation/compare/`.

## Why we do this, and how each round runs

The point is to improve the game, not to show off. Every round must leave behind:
1. **Gaps**: things a real ground has that the tools can't build. They go into
   BACKLOG.md section 12 under the round's heading, numbered.
2. **Tweaks**: things the tools can build but that look or read wrong (finishes,
   proportions, defaults). Also into the backlog.
3. **Player friction**: anything that was fiddly, refused without help, or
   took many repeated steps. If the script needed it, a player will too.
4. **Bugs**: fixed on the spot where small (and noted here), otherwise logged.
5. **Learnings**: what makes a ground read as itself, so defaults and new
   pieces aim at that. Kept in the list below and added to each round.

### What we've learned so far
- **Round everything.** Real modern grounds are one continuous shape: boxy
  joins and stepped edges give a build away more than any detail. Curved stand
  backs, corners that match their neighbours, stand ends that open onto the next
  stand, and one smooth shell over the whole ground came out of this (round 3).
- From the air, the roof and the outer wall are the ground. The wall has to
  carry its style over its whole height, or it reads as a generic box (fixed in round 3).
- From inside, the details make it real: vomitories, the tunnel, lettered seats,
  LED tier fronts and the ribbon, video boards, a full crowd with its tifo.
- Even heights matter most for modern bowls. One low corner or a stepped top
  edge gives a recreation away straight away.
- Night with a lit skin is the strongest identity tool we have (San Mamés).
- Seat lettering only reads with short words (5-8 letters) and must stay clear
  of the tunnel and vomitories.
- Real capacities don't map one-to-one: check the place count against the real ground.

### The plan: turning the learnings into the game

| Learning | What we build (BACKLOG.md item) | Order |
|---|---|---|
| From the air, the roof and the outer wall are the ground | Wall styles over the whole height (done); a true white finish (335); lighter fins (338); heritage windows that aren't portholes (337); a wave roof that drapes over the outside (327) | 1, 4 |
| Uneven heights give a recreation away | **Curved stand heights** (344): a crest in the middle, lower at the ends, with wall and roof following; corners that match their neighbours (330); an even skin top edge (329); a low stand that can drop its own roof under a ring (333) | 3 |
| From inside, the details make it real | Seat lettering you can place, on any tier (331, 332); spread vomitories along a stand in one go (341); vomitory advice that matches the sim (340); glowing skins that don't light the inside (334) | 1, 2 |
| A lit skin at night is the strongest identity tool | ETFE rib patterns and a separate night colour (328) | 4 |
| Seat words must be short and clear | Lettering placement and size, kept clear of the tunnel and vomitories (331) | 2 |
| Capacity has to match the real grounds | Check seats per row and tier depth against real grounds (336) | 5 |
| Building a famous ground takes too many steps | Photo mode (342); copy a look to every stand (343); an oval tool that offers settings that fit (339) | 1 |

Order: 1 quick fixes and friction; 2 lettering; 3 heights; 4 roofs and skins;
5 capacity scale; then re-run round 3 and re-grade against this list.

## Round 3, v2 (after the game work it asked for)

Open them yourself: **Main menu > Famous grounds** (saves in `data/famous`,
written by `tools/recreations_r3.gd --ground=<name> --shot=save`).

| Ground | Grade | Places (real) | What's new |
|---|---|---|---|
| Stade Vélodrome | B+ (was B-) | 65,804 (67,394) | One smooth white shell, high over the sides and dipping behind the goals, its hem following the wave; curved Virages behind the goals; STADE VELODROME on the outside; MARSEILLE in the seats; a crest mosaic tifo with the whole ground in stripes |
| Celtic Park | B (was B) | 59,882 (60,411) | Green cladding with CELTIC PARK, grey steel frame over the roofs, CELTIC in the North stand's seats, the old main stand under its own lower roof |
| San Mamés | B (was B-) | 55,772 (53,331) | Ribbed skin white by day, red at night, one even top edge, three tiers all round |

Learned: build at real row counts. Our stands had been far too deep to make
up for low seat density; at real density the real row counts give the real
capacity.

## Round 3: Celtic Park, Stade Vélodrome, San Mamés (inside and out)

Built with everything added since round 2: placed vomitories (about one per
1,200 places) and the players' tunnel, seat lettering and patterns, LED tier
fronts and the ribbon ring, video boards, press and directors' boxes, crowd
culture and tifos, statues and club gates outside, and wall styles that now
run the full height of the stand. Script: `tools/recreations_r3.gd --ground=celtic|marseille|bilbao
--shot=aerial|inside|outside`. Shots: `docs/recreation/round3/`.

| Ground | Grade | What works | What still gives it away |
|---|---|---|---|
| Celtic Park | B (was B-) | Big two-tier North stand with the name on the roof and CELTS in white seats; LIONS 67 lettered in the east end; hooped (striped) seats in the old main stand; a heritage red-brick frontage with gates, statues and the megastore; vomitories all round; the tunnel with its canopy in the middle of the main stand; video boards in two corners; a green and white full house with the hoops tifo | The real main stand roof sits high above an old low stand (ours does too, but it reads as a gap from the pitch); the real corners are infilled to one continuous height; the bowl is bigger (60,000) than our plot allows (44,600) |
| Stade Vélodrome | B- | Steep single-tier Virages with DROIT AU BUT in the seats and the sky-blue and white tifo; two-tier sides with LED fronts; a continuous white ring roof; low single-tier corners; ultras with red flares | The famous roof is a soft, rolling white wave that spills down the outside walls; ours is flat panels (the "wave" edge only shapes the front). The outside is pale concrete panels, not the white roof skin |
| San Mamés | B- | A continuous three-tier box wrapped in a glowing red ETFE skin at night; red seats with ATHLETIC and LEHOIAK lettering; LED tier fronts and the ribbon ring in red; tunnel and vomitories in the main stand | The real skin is white in the day and only lit red; its lattice is long horizontal ribs, not diamonds; the roof edge is a thin white rim. Ours steps along the top where the corner and end walls stop at different heights, and the glowing back walls show from inside |

Changes this round made to the game:
- A stand's wall style now covers the whole wall: the end walls and a closed
  roof back take the chosen style (before, they kept a plain trim colour), and
  a closed back is built as the wall itself, right up to the roof, so the
  facade pattern, band and coping run the full height. Heritage frontages get
  a row of arched windows per storey.

Bug found and fixed: wall styles only covered the bottom of tall walls (above).

Gaps, tweaks and friction from this round: BACKLOG.md items 327-343.

## Round 2: real photo vs our v1 vs our v2

| Ground | v1 | v2 | What v2 fixed | What still gives it away |
|---|---|---|---|---|
| Signal Iduna Park | D+ | C+ | Yellow A-frame pylons outside the roof, one continuous roof ring, rounded corners, white steel trusses on top, glazed facade with the yellow band | Pylons still slimmer and fewer than the real 8; roof sheeting reads as fine noise from the air; the real roof opening is pitch-sized, ours is smaller; seats should be black with yellow blocks (seat patterns exist; now used in v3); no Borusseum/forecourt |
| Anfield | C- | C | White roofs with the long top trusses, the tall Main Stand, glazed and closed roof ends, player banners | The Main Stand's roof should fold down at the ends (a cranked roof shape); its white cladding reads as brick in our closed ends (paint choice); the real ground is a tight rectangle with square corners and no roof ring; terraced streets right up to it |
| Old Trafford | C | B- (v4) | White space-frame roof over a continuous ring, red cladding; v3: 3-tier corners make one continuous bowl (99,750 places), corner walls take the stand's paint | v4: squarer corners (roundness 0.3) and a smaller roof reach make the rectangle. Still: corner roofs lack the space-frame trusses (roof shape not copied to the corners in the script); the real roof is lighter and more open; the grey bays between red panels; the glass corner atrium (now a piece) |
| San Siro | D+ | C+ (v5) | Ramp towers now stand outside the bowl as banded drums; upper tiers close their ends | Read as a tall box of vertical fins, not the low curved stack of open tiers; the giant red box girders; an oval plan. v3 added the "open tiers" facade and box-girder roof supports; v4 has 3-tier rounded corners with the bands wrapping round, so the bowl reads as one curved stack. Still missing: the ramp drums read too small, the real girders cross over the roof diagonally, the low wide proportions |

| Tottenham Hotspur Stadium | C+ | B- (v2) | Oval bowl from tiered rounded corners, grey ring roof with a clear inner strip, dark seats, single-tier home end | v2: split facade (glass skin below, grey tiles above). Still: the real bowl is almost circular (sides bow out); the polished roof rim overhangs the facade |

| Craven Cottage | B- | B- (v2, from the stands) | Classic gable roof on pillars over a low brick stand (heritage facade outside), slim masts, steep modern stand opposite, dark seats | The real Johnny Haynes roof is lower and longer with a cream fascia and the club crest on the gable; the real Riverside stand behind the camera is huge and new; we have no wooden seats; crowd density |

| Allianz Arena | C+ | B (v3, set back) | New ETFE cushion finish: a diamond lattice of pillows glowing at night, on an oval bowl with 3-tier rounded corners and a ring roof | v2: the new curved skin bulges out and curves into the roof. Still: the bands step on the corners; the real top edge is smoother. The esplanade and bridge in front; a dusk sky (ours goes to full night) v3: every stand set back 4 rows, so the corners sweep round and the bowl reads as an oval. |

| Parc des Princes | C | C+ (v2) | New "concrete ribs" facade: leaning ribs that rise over the roof, round the corners too; grey ring roof with girders; blue seats | The real ribs are fewer, fatter and curve out over a much lower bowl; the roof is a flat ring of grey panels between the ribs; ours is too tall |
| Celtic Park | C | B- (v2, full house) | Green steelwork, 2-tier stands, rounded corners, name on the main stand roof | v2: a full green-and-white house. The real main stand roof is much higher and lighter; seats are near-black |
| Santiago Bernabéu | - | B- | Closed lattice lid over the pitch, 360° video ring with the score, 3 tiers with LED tier fronts, steel-plate walls, roof floodlights | The real lid is lighter and translucent with deep white trusses; its ring curves in at the corners. v2: the closed lid now runs over the whole bowl with a skirt down to the stand tops, so no sky shows at the corners. The real tier fronts are thin LED strips |
| La Bombonera | - | B | Three steep stacked terrace tiers (40° rake) with painted yellow tier fronts, a rounded horseshoe end, a flat side of boxes, a fence, the latin crowd with flags, smoke and confetti at night | The real flat side stands right against the end (ours leaves a gap); its boxes should be full and lit; the real upper tiers overhang more steeply and the roof is a thin concrete lid; streamers hang off the fronts |
| Emirates Stadium | - | B- | A red three-tier bowl with fully rounded corners, a ring roof with white space-frame trusses and roof floodlights, a thin LED club-tier band, the dark track surround | The real roof sits higher and lighter, its trusses span the opening; the club tier is a narrow band of boxes; the corner curves are wider. Found and fixed on the way: a ring of thirty roof lamps blew the pitch out white (lamps now share the light) |

What round 2 added to the game (all player tools, not special cases):
A-frame and box-girder pylons with their own paint; roof ends open / closed /
glazed; the "open tiers" facade; ramp and stair towers that stand against the
outside of a stand; memorials and named gates with the player's own words; a
ground sign; floodlight count, height, colour and lamp heads; goal and line
colours; whole-wall murals; copy look from another stand.

New gaps found in round 2 (added to BACKLOG section 12):
- Cranked / folded roof ends (Anfield Main Stand)
- Roof opening size as one setting for a ring roof (Old Trafford, Dortmund)
- Corner atrium pieces (glass corner entrance blocks)
- Oval plan for the whole bowl (San Siro) - partly answered: 3-tier rounded corners now close the bowl
- Corner stands were never limited; the round 1-2 scripts just built them single-tier. Round 3 uses tiered corners
- Metal roof sheeting needs a far-distance LOD so it reads smooth from the air

## Round 1

Grades: how close a fan would say it looks (A = instantly recognisable, F = no).

| Ground | Grade | What works | What's missing (the gaps) |
|---|---|---|---|
| Signal Iduna Park (Dortmund) | C | Steep single-tier south end, yellow steel, filled corners, mast roofs, German crowd | The famous **yellow pylons outside the roof** (8 tall yellow towers holding the roof), a **continuous roof ring** over stands and corners, the **black/yellow facade band**, the Yellow Wall needs **vertical scale** (25k in one stand: our max depth is 12 rows) |
| Anfield (Liverpool) | C- | Huge 3-tier Main Stand towering over the rest, red seats, glass facade, name signs | **Roof heights don't step down** from Main Stand to Kop like the real roofline, the Main Stand roof should **overhang its sides**, the **Kop's sloped roof** and its single huge tier, **Shankly Gates** and the **Hillsborough memorial**, corner infills should be **lower than the sides** |
| Old Trafford (Man United) | C | 3 tiers all round, curved corners, red seats, cantilever roofs, "MANCHESTER UNITED" on a stand | The **red roof masts** are close but the real ones are **one continuous cantilever ring with a single line of trusses**, the **South Stand is lower** (railway line behind it: we need a **railway** neighbour), the **brick and glass East Stand frontage**, **mega-store and statues** forecourt |
| Emirates (Arsenal) | B- | A bowl with rounded corners, translucent roof ring, red seats, player murals on the outside | The real bowl is **one continuous oval** (our corners are separate pieces with **seams**), the **wavy roof edge**, the **glass skin rising in one curve**, a **bridge entrance** over the railway, the **upper tier overhanging the lower tier** |
| San Siro (Milan) | C | Three tiers, red truss roof, spiral ramp towers | The **11 cylindrical ramp towers** wrapping the whole ground (ours sit on concourses and look small), the **roof on four corner towers** with **giant red girders**, the outer **spiral ramp cage** that defines the look, an **oval** bowl |
| La Bombonera (Boca) | B | Three steep stacked tiers on three sides, the flat palcos side, blue and gold, fence, South American crowd | The **"D" shape** (the flat side is the boxes, the others curve), **steepness beyond 40°** (it's near vertical), **murals** painted all over the outside, the **boxes stacked as a vertical wall**, a **tighter fit to the pitch** (no surround) |
| Craven Cottage (Fulham) | B- | Small classic ground, brick main stand with a gable roof, the river, pylons | The **cottage pavilion in a corner** (our clubhouse can't sit in a corner of the bowl), **Johnny Haynes Stand's Archibald Leitch facade** (needs a **heritage brick facade** with arched windows and gables), the **Riverside Stand right on the Thames** |
| Non-league (Ashby Town) | A- | One seated stand, a covered terrace, grass banks, rail, slim masts, clubhouse, tea bar, turnstile hut | **Dugout shelters on the halfway line in the bank**, **hard standing** path round the pitch, **advertising hoardings on the rail**, **a scoreboard on a post**, **perimeter fence with turnstile gate** |

## The gap list this produced (added to BACKLOG.md section 12)

### Shape and structure
1. Continuous bowls: corners that merge seamlessly into the sides (one oval or rounded-rectangle bowl piece), not separate blocks with seams
2. Oval / D-shaped grounds and curved side stands
3. Stand depth beyond 12 rows (big ends: 25-30 rows) and stands taller than the current tier limit
4. Upper tier overhanging the lower tier (cantilevered tier fronts)
5. Corner infills lower than the sides, at their own height
6. Rake above 40° for near-vertical South American stands
7. Pitch tight to the stands (no run-off) and sunken pitches

### Roofs
8. One continuous roof ring over stands and corners (with a single fascia)
9. Roof heights that step between neighbouring stands, with closed side gables
10. Roof structure outside the stand: pylons / masts / towers placed by the player (Dortmund's yellow pylons, San Siro's four towers, Cardiff-style masts)
11. Wavy and curved roof edges
12. Roofs carried by giant external girders (San Siro)

### Facades and outside
13. Heritage brick facade with arched windows, gables and pediments (Leitch style)
14. A glass skin that wraps the whole ground in one curve
15. External ramp towers wrapping the outside of the bowl (San Siro) and stair cores as big visible cylinders
16. Murals painted over the whole outside of a stand (Bombonera)
17. Memorials, gates (Shankly Gates), statues of chosen poses and plaques
18. Bridges over railways/roads to entrances; a railway line as a neighbour

### Pieces placed anywhere
19. Buildings (cottage, clubhouse, scoreboard) placed in a corner of the bowl
20. Dugouts placed into a bank or stand front at the halfway line
21. Scoreboard on a post; hoardings on the rail
22. Hard standing path round the pitch inside the rail

### Seen from the pitch
25. Executive boxes / "palcos" need a pitch-side frontage: rows of glazed boxes with
    balconies and dividers, not a flat painted wall (Bombonera's south side reads as a
    blank blue wall from the centre circle)
26. Upper-tier fronts should show a fascia with lettering/LEDs and the seats behind them
27. Corner stands seen from inside show their stepped outer edge; a continuous bowl needs
    a smooth top edge

### Crowd and life
23. A full Yellow Wall needs a much bigger crowd density on safe standing
24. Giant flag displays sized to a whole stand
