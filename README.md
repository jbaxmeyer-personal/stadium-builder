# Stadium Builder

**Play it (Windows):** [download the latest build](https://github.com/jbaxmeyer-personal/stadium-builder/releases/latest/download/StadiumBuilder-Windows.zip),
unzip it and double-click `StadiumBuilder.exe`. All builds: [Releases](https://github.com/jbaxmeyer-personal/stadium-builder/releases/latest).

Design-loop prototype. See `CLAUDE.md` for scope and rules.

## Play

    godot --path .          # runs view/main.tscn

- **New game:** set up your club first: name, short name, founding year, three club
  colours (presets or the full colour wheel), a badge (shape, pattern, symbol, letters,
  stars) or your own uploaded PNG/JPG logo, the ground's name, surroundings and sky.
  Change any of it later with the shirt button in the top bar.
- **Famous grounds** (main menu): real stadiums (Celtic Park, Stade Vélodrome, San Mamés)
  rebuilt with the game's own pieces. Open one to look round it, play on from it, or change it.
- **Photo mode:** the Photo button (or H) hides the interface, labels and highlights; F12
  saves a screenshot; H or Esc comes back.
- **Two modes** (top left): **Build** shows only what building needs; **Matchday** hides the
  building tools and shows Play, the next fixture, the table and the result card.
- **The build panel** (left) drills down: categories (Stands, In the bowl, Transport, Roads &
  paths, Landscaping, Around, Land, Looks, Select, Bulldoze) → items → the selected thing's
  settings, with a back arrow and a breadcrumb. The Stadium / Concourse / Underground tabs
  sit at its top. Drag an item onto the ground, or click it and click the ground.
- **Plan, then confirm:** in Build mode changes that cost money are a plan. The list bottom
  right shows each change and the total; **Confirm** pays and builds, **Cancel** puts
  everything back. If the plan costs more than you have, it says by how much. Colours,
  signs and looks are free and instant.
- **Tools** (bottom left): undo, redo, zoom, rotate, home, and view options: roofs off,
  walls down (cutaway), hide the town, walking times. Views only.
- **Settings** show a one-line explanation in the status line (bottom) while the mouse is on
  them; long option lists are dropdowns.
- **Everything starts bare:** a new stand is open to the sky with no name or extras; the
  pitch has no boards, dugouts, corner flags or nets. Add each layer yourself (a roof costs
  money but keeps fans coming in rain and snow).
- **Roads & paths, landscaping:** drag to draw a line (hold Shift for an area); bulldoze
  drags clear them. Car parks, bus stops and stations only bring fans if they sit on the
  street at the plot edge or an access road joins them to it ("⚠ NO ROAD" shows if not).
  Fans walk faster on paving than grass; a long walk puts some off ("LONG WALK").
- **Click a stand** for its settings: add or remove rows or tiers, extend or shorten, roof, walls, seat colour,
  corner shape, its name sign (on/off, text, roof or wall, size, colour, lit at night),
  roof crest (on/off, position, size, lit), seat pattern (rows, blocks, checks, mosaic,
  a word, a crest), extras (flags, LED strip, clock, banners), mounted gear with its own
  options (video board size/frame/content, scoreboard digits, speaker type and colour),
  demolish. Corner stands get the same extras.
- **Looks** also sets the pitchside: ad boards, dugouts, corner flags (pattern, pole and
  flag colours) and the surround (grass, artificial, running track, gravel).
- **Top bar**: club, cash, fans, capacity, mood, division and promotion progress; the chart
  opens the history books (seasons, a year-by-year profit and loss, this season's matches,
  charts); the coin opens **Finances** (a ledger of money in and out per line, last match,
  season, per match and trend, plus every money lever: ticket and kiosk prices, staff,
  season tickets, concerts and sponsors, with a live forecast of what your changes do to
  the next home match); the shirt opens the club (identity, badge); the cog opens settings.
- **Competitions:** a National Cup runs alongside the league: midweek night matches,
  drawn round by round (any division, home or away, a neutral final), penalties if
  level, prize money that grows each round. Finish in the First Division's top eight
  for continental nights next season (Champions Cup 1-4, Continental League 5-6,
  Conference Cup 7-8).
- **Getting in:** fans only get into a stand through the **turnstile gates** you place
  (Stands > Turnstile gate) against its outside wall; a stand with none shows NO GATES and
  takes nobody. More gates, shorter queues. (Old saves keep their automatic gates.) Upper tiers need stairs,
  spiral ramps, escalators or lifts (Concourse > Stairs & lifts). Fans who can't get
  in by kick-off are late and unhappy; the stand card estimates the queue.
- **Stand shape:** rake (15-40°), front-row height and extra concourse behind; shallow
  stands are cheap but worse views, very steep ones make some fans nervous.
- **Signs anywhere:** 3D lettering, crests, banners, player banners and murals on any
  wall of a stand, each with depth (paint-thin to deep), font, colours and lighting.
- **Sponsors** (Finances, and at the board meeting): the shirt sponsor, kit supplier and
  official partners sign on their own; what they pay depends on your division and last
  season's average home crowd, and each runs 1-4 seasons before it is re-signed at what
  the club is worth then. **Stadium naming rights** are your call (from 10,000 fans): each
  season brings 2-3 offers, longer ones paying a little more a season, some with a clause
  (+30% if promoted, or -20% if relegated). A deal can't be broken, so a long one locks
  in today's money even if you go up. The ground takes the sponsor's name; fans grumble
  in its first season only. Deals pay per league match, home and away.
- **Promotion needs a graded ground** (like real leagues): the Third Division wants 4,000
  places, floodlights and a quarter of places under a roof; the Second 12,000, 60%
  covered, half seated; the First 25,000, 90% covered and seated. The League window and
  board meeting list what's met (✓) and missing (✗); the advisor warns you in the
  promotion race. Finish in the top three without it and promotion is on hold: build what's
  missing before you start the next season, or you stay down.
- **Rivals and luck:** other clubs' budgets creep up 4% a season, so a budget that stands
  still slides down the table, and every season each club (yours too) gets a luck swing:
  a well-run small club can surprise everyone, a big spender can flop. The board keeps 20%
  of the surplus for building and the costs it doesn't itemise.
- **Supporters** grow with wins, mood and atmosphere, but each division has a ceiling
  (about 12,000 in the Fourth up to 150,000 in the First): growth slows as you near it
  and fans drift away above it, so staying down forever stops paying. Promotion brings
  8% more fans and a happier crowd; relegation loses 6% and dents the mood.
- **Getting here:** fans travel each division's way. In the Fourth most walk (the town
  has about 10,000 locals within walking distance, nothing to build); each division up,
  more come from further away by car (car parks 400, taxi ranks 300, multi-storeys
  2,500, garages 4,000), bus (stops 1,500) or rail (subway 25,000, train station
  20,000). When one way is full, half of those fans try another way with room; the rest
  stay home. The match report shows each way: how many wanted to, and the room for them.
- **Money:** income comes from tickets, food, drink, shops, hospitality, sponsors and TV;
  costs are wages, club overheads (bigger each division up), stewards per fan, upkeep,
  power and water, and interest if you're in debt. Too deep in debt at the end of a season
  and the club goes into administration: 10 points off and wages capped until you're back
  in the black. Spend nothing on the squad and you'll lose most games; spend everything
  and you'll climb, but the ground (and the bank balance) won't keep up.
- **A home match** (about 20 seconds, click anywhere to skip): three shots of the fans
  arriving as the ground fills (different each time), the teams walking out, a 90-minute
  ticker with the crowd up for every goal, then full time: Back to building, Match report
  or Next match. The **match report** opens with **What the fans wanted**: a bar per need
  (a ticket, getting here, in by kick-off, food, drinks, toilets, the shop) showing who got
  it, who gave up queueing and who had nothing near, with tips on what to build and where.
  Then sections (Getting in, Half-time, Getting here, Money, Mood); every problem names its
  stand or concourse, and Show me flies the camera there and marks it on the ground.
- **Needs map** (the Needs view toggle, or Map in the report): the stands and concourses
  tinted green to red by how many fans there went without food, drinks, toilets, the shop
  or a timely way in at the last home match. Build where it's red.
- **Advisor** (Tips in the top bar): short suggestions on what to build next and where,
  each with Show me or Map. It never builds anything. After a match where something went
  badly wrong it speaks up once.
- **Sim rest of season** (under Play match) plays every match left at once and opens the
  **season report**: the result and the board's verdict, every result, points through the
  season, the table, each home crowd against capacity, profit per match and the full
  ledger, the fans, what they wanted over the whole season and what to build next. The
  season-end card has a Full season report button too.
- **Play match** (Matchday mode) plays the next matchday: your game (home or away) and the
  rest of the league. Seasons are a 20-team league, home and away (38 matchdays); the top 3
  go up and the bottom 3 go down (none up from the First, none down from the Fourth). The result card shows your score, scorers, shots, possession, league position
  and the money in and out; the trophy button opens the table, all results, your fixtures
  and the **squad budget** (players' wages per match: spend more for a stronger team). The
  **board** sets it before every season, the first one included, at what the club can
  sustain: last season's income per match less its running costs (adjusted for the new
  division after a promotion or relegation), plus a little from savings well above a
  reserve. Before the first season it budgets from its crowd target instead (about 40% of
  your starting supporters), so a new club starts below a typical side and has to build
  up. At the **board meeting** you can nudge it up to 25% either way; it stays fixed during
  the season. The squad readout is only a rough guide (Well below average .. Strong).
  Every season, the first included, the board sets an average home crowd target.
- **Select** (the arrow) lights up whatever a click would pick, in any view: a stand, an
  outside building, or a kiosk or toilet on open concourse paving even from the Stadium
  view. **Roofs off** also hides lamps and speakers hung from the roofs; the Concourse
  view hides them too.
- **Build menu:** ◀ (or Tab) tucks it away to a small tab on the left, ▶ brings it back;
  it also slides away while you drag something out and comes back when you let go.
- **Mouse:** wheel zooms toward the cursor; left-drag on the ground moves the map;
  right-drag rotates and tilts; middle-drag also moves. A click (no drag) uses the tool.
- **Start:** a new game is a plot in the middle of town with the pitch in the middle. Move
  it with Stands > Pitch: stands move with it, and any that would no longer fit show in
  red and you're asked to confirm.
- **Building a stand:** Stands > Stand (pick the seating new stands get underneath), then
  press on the strip beside the pitch and drag: along the touchline sets its length, away
  from the pitch sets its depth. Release to build. A plain click builds a short stand.
  Every stand is built the same way; each tier has its own **seating** (terrace, safe
  standing, seats, family or premium), changed on the stand's card. **+ Row** adds one real
  row of seats (three rows to a tile of ground); rows climb in small risers, one row of
  seats on each.
- **Floodlights:** a new ground has none. Put up masts yourself (Stands > Floodlight
  mast: pylon, slim pole, candle or mast; two or more light the ground; select one to set
  every mast's height, lamps and colour) or tick Floodlights on the roof in a stand's card.
  Without lights, evening fixtures move to a weekday afternoon and fewer fans can come.
- **Concourse paving:** Roads & paths has a **Concourse** path (poured concrete, like the
  concourses) to lead fans from the gates. Looks > Concourse paving picks what every
  concourse is paved with (any path surface); a stand's Look tab can override it.
- **Vomitories and the tunnel** (Stands menu): fans get from the concourse to their
  seats only through vomitories you cut into a stand (about 80 fans a minute each; a
  stand with none gets nobody, too few means late fans and fewer half-time trips). Every
  ground needs one players' tunnel, in a side stand. Both take the seats they cut through,
  as does a press box. The ribbon board is one ring round the whole ground and needs an
  upper tier.
- **Gates:** Stands > Turnstile gate (gatehouse, modern, doors or an old brick hut),
  against a stand's outside wall or out on concourse paving or a path; each gets about
  3,000 fans in by kick-off. Gates serve the
  whole ground: fans queue at the nearest gate they can walk to along paving (concourses
  and paths, not grass) and walk on to their seats. A stand no gate reaches stays empty
  (NO WAY IN); shared gates queue longer and long walks make fans late (LONG WALK).
- **Turning buildings:** R or Shift+wheel turns the building in hand before you put it
  down; Turn on a placed one (concourse items too).
- **Right-click or Esc** puts the tool down (again: clears the selection; once more with
  nothing in hand opens the menu: save to named slots, load, settings, new club, quit).
- **Looks > Sky & surroundings** also sets the crowd's culture (British, ultras, South
  American, German, Japanese/Korean) and floodlights (slim masts, pylons, candles...).
- **Keys:** WASD/arrows move, Q/E rotate, R/F zoom (R turns a building in hand), Ctrl+Z undo, Ctrl+Y redo (the ↶ ↷
  buttons bottom left too; anything since the last match or confirm can be undone), H photo
  mode (hides the interface), F12 screenshot, Ctrl+1..4 remember a view and 1..4 fly back.
- **Placed buildings:** click one, then Move (pick it up and drop it elsewhere, free) or
  Turn (a quarter turn). Stands: "Copy look from" another stand on the Look tab.
- **Money:** the Money tab of the club history has bank loans (repaid a slice per match).
  The Club window sets kiosk prices (food, drinks, merch), matchday staff (stewards,
  catering) and season tickets; the league window shows what the board wants this season.
- **Rows:** with a kiosk, bus stop or any ground piece in hand, drag to lay a row of them.
- **Stand card:** "Away end" sets a stand aside for visiting fans; old stands can be refurbished.
  "From pitch" sets how far back a stand stands (0-8 rows; "All stands" for the whole bowl):
  set back, rounded corners sweep round in wide curves into one oval bowl.

See ROADMAP.md for what's next.

## Running headless (Godot 4.7)

On a fresh clone, build the class cache once (it lives in the git-ignored `.godot/`):

    godot --headless --import

Tests (GUT, config in `.gutconfig.json`):

    godot --headless -s addons/gut/gut_cmdln.gd

Watch the test count: GUT reports "All tests passed" even when a test script fails to
parse and is skipped (the parse error is printed above the summary).

One matchday per layout, plus a side-by-side table when given 2+ layouts:

    godot --headless -s tools/run_matchday.gd -- data/layouts/terrace_wall.json data/layouts/seated_bowl.json --seed=42 [--big] [--opponent=Name]

Layout comparison (the gate check): N seasons of each layout; season k uses seed S+k for both:

    godot --headless -s tools/compare_layouts.gd -- data/layouts/terrace_wall.json data/layouts/seated_bowl.json [more.json ...] --seed=1 --seasons=200 [--show-season]

With two layouts it adds paired B - A columns; with more it prints one column per layout.

Growth check: a simple bot plays from an empty plot and prints one line per season:

    godot --headless -s tools/autoplay.gd -- --seasons=8 [--seed=S]

ASCII map of a layout (debug):

    godot --headless -s tools/print_geometry.gd -- data/layouts/seated_bowl.json

## Layout

- `sim/` pure simulation (`RefCounted`, no Nodes): `Layout`, `Stand`, `Facility`, `ClubState`, `Fixture`, `QueueModel`, `MatchdaySim`, `MatchdayReport`, `Season`, `SeasonReport`, `SimConfig`
- `data/` all tuning: `tuning.json`, `stand_types.json`, `facility_types.json`, sample `layouts/`
- `tools/` headless runners
- `tests/` GUT tests
