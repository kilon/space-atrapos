# Proteas - the game's own GDScript

# pt-start | Getting started
Proteas is the game's own programming language, and the tool you use to look into the game while it runs and to change it. It is a dialect of GDScript, the language the game itself is written in, so everything you know of GDScript works unchanged. This book explains the language and its files, the IDE in Talos, the console you can open in the game itself, and the Game API: the calls and objects through which code reads and drives the game. Every block of code here can be run from the page with its **Run** button, and you can edit it first.

## pt-what | What Proteas is | keywords: Proteas, GDScript, dialect, cpc, live coding, unit
Proteas is a **dialect** of GDScript: every GDScript is valid Proteas, so every script of the game can be read and edited in it, new scripts (called **units**) can be written in it, and the game can be driven from it while it runs. Its own files, `.cpc` (Cyclic Proteas Code), are made for live coding: save one and the running game takes the change at once, without a restart. Proteas may one day grow syntax of its own, closer to Python; it would be translated to GDScript in one place, and plain GDScript would stay valid. The same IDE also opens inside Morpheas, as its **Code** pane beside the viewport (**Ctrl+Shift+E**), on the code of the asset shown: saving there builds the asset again at once.

The language gives you the whole of GDScript: `var`, `func`, `class`, `signal`, `if` / `elif` / `else`, `for`, `while`, `match`, lambdas, `await`, static typing and annotations. What Proteas adds is **Game**, the game's API: your credits, cargo and ship, the star systems, the planets, the missions, the people and the clock, as ordinary calls and objects. There are three places to use it: the console's Proteas tab (a REPL: type a line, press Enter, see the value), Talos > Proteas (an IDE with the Object Inspector and a debugger) and `.cpc` files edited anywhere, which the game compiles when they change.

```proteas
Game.help()
```
~ Everything Game can do, as the game itself prints it. It works at the title screen as well as in a game.

## pt-first | Your first lines | keywords: first, hello, try, Run, value
A snippet is a few lines of GDScript run now. The value of its last line, if that is an expression, is shown under it. Press **Run** below, then change the code and run it again.

```proteas
Game.Player.Credits
```
~ Your credits. At the title screen, with no game loaded, there is no player and it says 0.

The next block is a small program. A `var` at the top level lives on in the **workspace**: the next snippet you run (here or in the console) still knows `n`, until the game closes.

```proteas
var n := Game.itemIds().size()
n * 2
```
~ How many kinds of item there are in the game, doubled. A workspace variable keeps its value from one run to the next.

```proteas
Game.say("hello from Proteas")
"said it"
```
~ A line in the event log (bottom left in a game; at the title there is no log, so nothing is seen).

In a game, open the console (the key under Esc, `~`) and click its Proteas tab to type the same things. The console is explained further down.

# pt-language | The language
Proteas is GDScript, so the engine's own documentation of GDScript is Proteas's too. What follows is what is particular to the game: how units are stored and compiled, the rules that keep live reloading safe, and how a unit is run.

## pt-units | Units and .cpc files | keywords: cpc, unit, file, compile, header, generated, gd, live, reload, watch
A **unit** is one script. A `.cpc` unit is Proteas source; beside it the game keeps the `.gd` that it compiles to, and that `.gd` is what the game actually runs.

- **Compiling** writes `<name>.gd` next to `<name>.cpc`, with a first line saying it was generated, so its line numbers are the `.cpc`'s plus one. Never edit the `.gd`: the next save of the `.cpc` overwrites it, and the IDE opens it read only.
- **Live**: saving a `.cpc`, in the IDE or in any text editor outside the game (while it runs from the project, the game watches the files' times), compiles it and hot-reloads the `.gd` into the running game. Objects made from it take the new code at once.
- **New units** come from Talos > Proteas (File > New unit, which asks for a name and puts the file in the folder picked in the Project Manager): a template whose `run()` says hello and returns your credits.
- A unit uses Game through `const Game := preload("res://scripts/proteas/pt_game.gd")`; the template has the line, and the console and the examples on these pages have it implicitly.
- A `.gd` of the game can be opened and edited in the IDE too: saving it reloads it the same way.

When you press **Run** on one of this book's examples, or Enter in the console, Proteas wraps your lines in exactly such a unit, with Game in scope, compiles it and calls it. This is the function that does it:

::source res://scripts/proteas/pt_run.gd eval | The REPL's engine: the snippet becomes the body of a generated run(), compiled and called, and its last value or its error is given back.

## pt-live | Live coding rules | keywords: live, hot reload, member, variable, class_name, restart
The running game reloads changed scripts in place, and its objects keep their data. So a few habits make every change reachable without a restart:

- Add new state to a living object through `set_meta` / `get_meta`, or a child node of its own, rather than a new member variable.
- Do not remove member variables while the game runs; leave an unused one in place.
- Give a new unit no `class_name`: load it by its path (`load("res://...")`).
- Code that builds something once should notice when its result is stale and build it again (compare a signature kept in a meta, watch a file's time, or make a piece when it is missing).

## pt-run | Running a unit | keywords: run, main, Run, F9, debug, worker, main thread
A unit can be run on its own: Proteas calls its `run()`, else its `main()`, and shows what it returns.

- **Run** (**F9**) runs it under the debugger, on a worker thread, when it has breakpoints; without breakpoints it runs on the main thread.
- **Run without debugging** (**Ctrl+Shift+F9**) always calls it on the main thread.
- **Check syntax** (**Ctrl+F9**) compiles the unit on the side and reports its errors without running it.
- From code: `Game.run("res://scripts/proteas/units/my_unit.cpc")`.
- Game's functions are safe from a worker: they wait for the main thread to do the work.

::demo keys proteas_run proteas_run_plain proteas_check proteas_stop | The IDE's running keys, as bound now.

That last rule is how the Game API stays safe while a debugged unit runs on a worker. Every call that touches the game's nodes goes through one small function that does the work on the main thread and waits for it:

::source res://scripts/proteas/api/api.gd main | The Game API's hand-over: a worker's call waits here while the main thread does the work.

# pt-tools | The IDE
Talos > Proteas (**Ctrl+4**) is an IDE laid out like Delphi's and Lazarus's: menus, speed buttons, a project tree and a structure tree on the left, the source in the middle, the Object Inspector on the right and the Messages and the debugger below.

## pt-ide | The IDE's layout | keywords: Talos, Proteas, IDE, menu, speed buttons, toolbar, Project Manager, Structure, Code Explorer, tabs, Messages, layout
The IDE has these parts:

- **The menu bar**: File (New unit, Open, Save, Save all, Revert, Close), Edit (Undo, Redo, Cut, Copy, Paste, Select all, Toggle comment), Search (Find, Replace, Find in files, Go to line, Go to definition, Peek definition), View (show or hide the side panes, Word wrap), Project (Refresh the project, Check syntax, Compile all units) and Run.
::gui proteas FileMenu EditMenu SearchMenu ViewMenu ProjectMenu RunMenu | The menu bar: File, Edit, Search, View, Project and Run.
- **The speed buttons** under it: New unit, Open, Save, Save all; Run, Pause, Stop; Step over, Step into, Step out, Run to cursor, Toggle breakpoint.
::gui proteas Newunit Open Save Saveall Run Pause Stop Stepover Stepinto Stepout Runtocursor Togglebreakpoint | The speed buttons.
- **The Project Manager** (left, top) lists every folder and script under `res://scripts`. `.cpc` units are in colour with Proteas's icon; a `.gd` made from one is dimmed. Double-click a file to open it; the folder picked is where New unit puts its file.
::gui proteas "tip:Project Manager" | The Project Manager.
- **The Structure view** (left, bottom) shows the open unit's class and what it extends, its signals, enums, constants, variables and functions, and its inner classes with theirs. Click one to go to it. The **Structure** button on the speed bar (after Save all) hides it, giving the code the room, and shows it again.
::gui proteas Structure | The Structure view.
::gui proteas StructureToggle | The Structure button: the Structure hidden or shown.
- **The source editor** (centre) has a tab for each unit, with an asterisk while it is unsaved.
::gui proteas Files WrapToggle | The tabs of the open units, and Word wrap.
- **The Object Inspector** (right) and **the Messages and the debugger** (below the source) have pages of their own, below.
::gui proteas InspectorTabs Messages | The Object Inspector's tabs, and the Messages pane.

::demo keys talos_proteas proteas_open proteas_save_all proteas_close proteas_find_files proteas_goto_line | The IDE's file and search keys.

## pt-editor | The source editor | keywords: editor, tabs, highlighting, folding, line numbers, completion, Code Insight, parameters, hint, definition, Ctrl+click, F12, find, replace, find in files, comment
The editor shows GDScript with its colours, line numbers, code folding, matching brackets, the current line lit, indent guides and several carets (**Alt+click**).

**Code Insight** is the completion that appears as you type: this unit's variables and functions, the project's classes, the engine's classes and, after a dot, their members (a local whose type is written or made with `.new()` is followed as well). After `Game.` it offers the Game API, and after `Game.Player.` the members of that class. **Ctrl+Space** asks for it at any time, and inside a call the line shows the function's parameters. **Go to definition** is **Ctrl+click** on a name, or **F12** with the caret on it, across all the project's scripts. **Peek Definition** - in the right-click menu on a name, or **Alt+F12** - shows the definition without leaving your place: a box opens under the line with the function whole (its `##` comments a scroll up), from whichever file it is in, its lines numbered as in that file. **Open** in the box goes there, **Esc** or the cross closes it.

**Find** (**Ctrl+F**) and **Replace** (**Ctrl+H**) open a bar under the source, with regular expressions, case and whole words. **Find in files** (**Ctrl+Shift+F**) lists every line of the scripts with a text in it in the Messages; click one to go there. **Go to line** is **Ctrl+G**. **Ctrl+/** comments the lines or uncomments them, **Ctrl+Shift+D** duplicates them, and **Alt+Up** / **Alt+Down** move them.

**Save** is **Ctrl+S**, **Save all** **Ctrl+Shift+S** and **Close** **Ctrl+F4**. Saving checks the unit's syntax: errors go to the Messages and the gutter, and a unit that does not compile is not reloaded into the game, so the running game is never given broken code.

## pt-inspector | The Object Inspector | keywords: Object Inspector, inspector, properties, events, signals, handler, connect, scene tree, node, live, collections, size
The Object Inspector looks at the running game. At the top is the **scene tree**: every node of the game, with branches opened as you expand them (the reload button reads the tree again). Pick a node to inspect it.
::gui proteas SceneTree "tip:Read the scene again" InspectorTabs | The scene tree with its reload button, and the Properties / Events tabs.

**Properties** lists each of the node's properties and its value now, read again every second. A collection (an array, a dictionary or a packed array) is shown as its type and size, such as `Array (12)`, rather than its whole content, so a huge list never swamps the panel; use the Variables tab of the debugger, or `Game.inspect`, to open one. Click a value to change it (a tick for true or false, otherwise a GDScript value such as `3`, `0.5`, `"text"`, `Vector3(1, 2, 3)` or `Color(1, 0, 0)`) and press Enter: the value is set on the running node.

**Events** lists the node's signals and what each is connected to. **Double-click one** and Proteas writes a handler into the open unit, `func _on_<node>_<signal>(<its arguments>) -> void:`, saves and reloads the unit, and connects the signal to it: on the node itself if it runs that unit, else on one above it that does, else on an object of the unit made for it. The connection lasts while the game runs; to keep it, connect the signal in your code (in `_ready`, say).

```proteas
Game.inspect(Game.world())
```
~ The same listing as text for the game's root node: null at the title screen, the Cosmos with all its properties in a game.

## pt-debugger | Messages and the debugger | keywords: Messages, debugger, breakpoint, Run, Pause, Stop, Program reset, Step over, Step into, Trace into, Step out, Run until return, Run to cursor, stack, variables, watches, console, output
The **Messages** pane collects compile errors (click one for its line), search hits and what runs return.
::gui proteas Messages | The Messages pane.

**Breakpoints** are set by clicking the gutter beside a line, or with **F5** on the caret's line. The Breakpoints tab gives each a condition (it stops only when the expression is true) and the hit count to stop at. **Run** (**F9**) with breakpoints runs the unit on a worker and stops at them: the line is lit, and the tabs below show the **Stack** (click a frame), its **Variables** (objects, arrays and dictionaries open), the **Watches** (expressions evaluated at each stop), a **Console** (an expression evaluated at the paused frame) and the run's **Output** (its prints and errors).

From a stop, **Run** (F9) goes on; **Step over** is **F8**, **Trace into** (step into) **Shift+F7**, **Run until return** **Shift+F8**, and **Run to cursor** **Shift+F4**, which also starts a run that stops at the caret's line. **Pause** stops a running unit at its next statement, and **Program reset** (**Ctrl+F2**) ends it. Every key can be changed in Settings > Controls under "Talos - Proteas".
::gui proteas Run Pause Stop Stepover Stepinto Stepout Runtocursor | The debugger's buttons.

::demo keys proteas_run proteas_breakpoint proteas_step_over proteas_step_into proteas_step_out proteas_to_cursor proteas_stop | The debugger's keys, as bound now.

## pt-repl | The REPL | keywords: REPL, console, Proteas tab, Enter, history, workspace, variables, tilde, completion, auto-complete, fish, suggestion, Tab
The console (bottom left in the game) has three tabs: the event log, the loading console and **Proteas**. Click its icon, or press **~** (the key under Esc; the action is `console`) to open it ready to type. It grows to twice its width and three times its height while you type, and every key is its own, so nothing you type steers the ship. **Esc** gives the keys back to the game.
::gui console:proteas "tip:Event log" "tip:Loading console" ProteasTab MinButton | The console's three tabs, with Proteas open, and its Minimise button.

::demo keys console | The console's key, as bound now.

**Enter** runs what you typed. The last line's value, if it is an expression, is printed under it in blue, and an error in red. **Shift+Enter** starts a new line, and blocks work as in a script: `for i in 3:` and then the indented lines under it. A `var` at the top level, such as `var x := 10`, stays for the runs after it (the workspace), and `Game.show(value)` prints a value in the console from anywhere: a function run later, or a unit. Try a loop and a variable:

```proteas
var total := 0
for i in range(1, 6):
	total += i * i
total
```
~ The sum of the first five squares. The loop is a block, and total remains in the workspace.

**Completion, the fish shell's way.** As you type, the rest of what you probably mean shows **greyed** after the cursor: the newest line you ran that starts with what you have typed, else the first name that fits. **→** or **End** (also **Ctrl+F** or **Ctrl+E**) takes all of it, and **Alt+→** (also **Alt+F** or **Ctrl+→**) takes one word of it.

Case does not matter, and it fixes itself as you type: a name that fits only in another case is written in that case at once (`ga` becomes `Ga` for Game, and `Game.Player.cre` becomes `Game.Player.Cre`), unless a name fits in the case you typed (`Game.cre` stays for `credits`) or the name is new, as after `var`, `const`, `func` or `for`, where it is left as you type it.

As you type a name, or after a dot, a **list** of what fits opens above the line, always inside the window, with 12 rows before it scrolls. **Tab** takes the chosen name, and once you have pressed Tab, **↓** and **↑** choose (before that they walk the history) (and **Page Up** / **Page Down** a page), **Shift+Tab** chooses the one before, **Enter** or **→** also take it, and **Esc** closes the list. With no list, Tab completes the one name that fits, or the part all those that fit share, always written in the name's own case (`ga` and Tab: `Game`). The names are Game's functions and objects (`Game.`, `Game.Player.`), your workspace variables and their members, and the engine's classes. This is how the key handler tells the keys apart:

::source res://scripts/ui/proteas_console.gd _fish_key | The suggestion's keys: take all, take a word, or Tab.

**Up** and **Down** bring back what you typed before; type part of a line first and they walk only the lines holding it. Each line comes once, and the history is kept between games (`user://proteas_history.txt`, the newest 1000 lines).

**Shortcuts.** The console lets you leave out `Game.`: `collisions()`, `say("hello")`, `Player.Credits += 100` and `Ship.Repair()` are `Game.collisions()` and so on. A member that only one of Game's objects has needs no object either: `Hull` is `Game.Ship.Hull`, `Give("ore", 5)` is `Game.Player.Give("ore", 5)` and `Hostile` is `Game.NPCs.Hostile`; a name several objects share, such as `Count` or `Position`, still needs its object. A line that is only a function's name runs it, so `collisions`, `collisions()` and `Game.collisions` all do the same, and brackets left open at the end are closed for you (`collisions(`, `say("hi"`). Your own names come first: a `var`, a function or a parameter called `credits` is yours, and the engine's names (`print`, `Settings`, `Vector3`) stay the engine's. The shortcuts are the console's alone; in a unit write `Game.` as usual.

```proteas
credits
```
~ Game.credits(), written the short way.

# pt-api | The Game API
Game is the game at a high level: in the REPL as it is, in a unit with `const Game := preload("res://scripts/proteas/pt_game.gd")`. Every function is safe from any thread. It comes in two shapes: plain functions (`Game.credits()`) and the Delphi-style objects (`Game.Player.Credits`), which you can mix freely. `Game.help()` lists the functions, and `Game.api()` the members of every object.

```proteas
Game.api()
```
~ Every class of the object API and each member, with what it is. Shown in the same way at the title and in a game.

## pt-api-you | You and your ship | keywords: Game, credits, items, give, take, fuel, refuel, ship, hull, repair, walker, onFoot, position, player
These functions work on you and your ship. In a game they read and change your real save, so run the changing ones knowingly; with no game loaded they give empty values (0 credits, an empty hold).

- `Game.player()` is your data (credits, items, equipment, skills).
- `Game.credits()` gives your credits, and `Game.giveCredits(500)` adds more (fewer when negative; never below zero).
- `Game.items()` gives your cargo as item to count, `Game.count("ore")` how many of one you hold, and `Game.itemIds()` every item there is.
- `Game.give("ore", 5)` puts items into your hold, as many as fit, and returns how many went in; `Game.take("ore", 2)` takes them out and returns true when you had them.
- `Game.fuel()` is the tank (0 to 1), and `Game.refuel()` fills it.
- `Game.ship()` is your ship, `Game.hull()` its hull, and `Game.repair()` brings hull and shield to full.
- `Game.walker()` is you on foot, `Game.onFoot()` whether you are, and `Game.position()` where you are, in metres.

Here is how a change reaches the game. `give` checks that the item exists and that there is room, then does the work on the main thread:

::source res://scripts/proteas/pt_game.gd give | Game.give: the item must exist, the hold must have room; the work is handed to the main thread.

```proteas
Game.itemIds().slice(0, 8)
```
~ The first eight item ids: usable at the title too, since the item table is data.

## pt-api-world | The world | keywords: world, playing, system, systems, systemInfo, planets, planet, ships, find, findAll, group, inspect
These functions look at the world around you; most need a game, and say so by returning null or an empty list at the title.

- `Game.world()` is the game's root node (null at the title), and `Game.playing()` is true in a game.
- `Game.system()` is the system you are in, `Game.systems()` every system, and `Game.systemInfo(id)` one system's record.
- `Game.planets()` are this system's planets, `Game.planet()` the one you are on or nearest, and `Game.ships()` the other ships here.
- `Game.find("Hull*")` is the first node so named (`*` matches anything), `Game.findAll("*Tree*")` all of them, and `Game.group("event_log")` the nodes of a group.
- `Game.inspect(Game.ship())` shows an object's properties as text.

```proteas
Game.playing()
```
~ True in a game, false at the title screen. Code that must work in both asks this first.

## pt-api-time | Time, talk and the rest | keywords: say, show, pause, resume, speed, after, every, cancel, cancelAll, shot, save, run, setting
- `Game.say("Docked")` writes a line in the event log; `Game.say("Hit!", "danger")` colours it (the kinds are info, combat, danger, good, loot, mission and quest). `Game.show(value)` prints in the Proteas tab.
- `Game.pause()` and `Game.resume()` stop and restart the game, and `Game.speed(0.25)` runs it in slow motion (1 is normal; the value is held between 0 and 16).
- `Game.after(3, func(): Game.say("later"))` runs the function once, 3 seconds on; `Game.every(1, func(): ...)` runs it every second. Both return a handle: `Game.cancel(handle)` stops one, and `Game.cancelAll()` all of them.
- `Game.shot("user://shots/")` takes a screenshot, `Game.save()` saves the game, and `Game.run("res://scripts/proteas/units/my_unit.cpc")` runs a unit.
- `Game.setting("fov")` reads a setting, and `Game.setting("fov", 80)` changes it and applies it.
- `Game.collisions()` shows the collision shapes near you - the boulders, trunks and the camps' walls and parts you and the people are held out by - and again hides them; `Game.collisions(true)` / `(false)` sets it.

The timers are small enough to read in full:

::source res://scripts/proteas/pt_game.gd _timer | Game.after and Game.every both make a timer here: a handle you can cancel.

## pt-api-objects | The game as objects (Delphi style) | keywords: Delphi, object, property, TPlayer, TShip, TShips, TPlanet, TPlanets, TMission, TMissions, TNpc, TNpcs, TGalaxy, TSystem, Player, Ship, Ships, Planet, Planets, Missions, NPCs, Universe, Make, HeightAt, Credits
Besides its functions, Game hands out the game as objects, the way Delphi does: classes named with a T (TPlayer, TShip, TPlanet...), properties you read and set as if they were fields, and methods named as verbs. Each object wraps the game's own node or record and is made when asked for, so it is cheap and the game never stores it. Code Insight completes the members after a dot, and `Game.api()` prints all of them. This API is a first draft and will grow.

- **`Game.Player`** (TPlayer): `Credits` and `Fuel` (0 to 1) can be set, as in `Game.Player.Credits += 100`; also `FuelMax`, `Cargo`, `CargoFree`, `Skills`, `Stamina`, `OnFoot`, `Position`, `Ship`; and the methods `Give(id, n)`, `Take(id, n)`, `Has(id)`, `Count(id)`, `Equip(id)`, `Reputation(empire)` and `ChangeReputation(empire, n)`.
- **`Game.Ship`** (TShip, yours): `Hull` and `Shield` can be set; also `HullMax`, `ShieldMax`, `Position`, `Velocity`, `Speed`, `Name`, `Kind`, `Empire`; and `Repair()`, `Damage(n)`, `DistanceTo(other)`.
- **`Game.Ships`** (TShips, the others here): `Count`, `Items`, `Item(i)`, `Near(metres)`, `Nearest`, `OfEmpire(e)`, `OfKind(k)`, each a TShip, as in `Game.Ships.Nearest.Damage(20)`.
- **`Game.Planet`** and **`Game.Planets`** (TPlanet, TPlanets): a planet's `Name`, `Kind`, `Template`, `Variation`, `Seed`, `Radius`, `Sea`, `Look`, `Position`; and `HeightAt(direction)`, `SurfaceAt(direction)`, `Altitude(point)`, `Profile(n)`, `Highest(n)`.
- **`Game.Missions`** (TMissions): `Active`, `Count`, `DockedAt`, `Offers`, `OffersAt(station)`, `Find(text)`, each a TMission with `Title`, `Description`, `Kind`, `Empire`, `Reward`, `Progress`, `Active`, `CanTurnIn`, and `Accept()`, `Abandon()`, `TurnIn()`.
- **`Game.NPCs`** (TNpcs): `Count`, `Items`, `Citizens`, `Hostile`, `Near(metres)`, `Nearest`, `OfRole(role)`, `Find(name)`, each a TNpc with `Name`, `Role`, `Model`, `Weapon`, `Health` (settable), `HealthMax`, `Dead`, `Position`, and `Say(text)`, `Damage(n)`, `Heal()`.
- **`Game.Universe`** (TGalaxy): `Current`, `Systems`, `System(id)`, `Find(name)`, `Empires`, `EmpireName(e)`, `Relation(a, b)`, `AtWar(a, b)`, `Allied(a, b)`, `Owner(system)`, each system a TSystem with `Name`, `Owner`, `OwnerName`, `Star`, `Pirates`, `Neighbours`, `Planets`.

The simplest of these to try needs no game at all. **`Game.Planets.Make`** makes a planet from its recipe alone, a look's template, a variant and a seed, without flying there, and its ground answers at once. The recipe's templates are in `Game.Planets.Templates`:

```proteas
Game.Planets.Templates
```
~ The looks a planet can be made from: alien, glacier, ocean, inferno, barren, the storm and ringed giants.

Here is the function that makes one. It builds a record from your arguments and hands it to the API's factory, which gives a TPlanet with its own ground shape:

::source res://scripts/proteas/api/planets.gd Make | Planets.Make: a recipe's record becomes a TPlanet whose ground shape is made on the spot.

```proteas
var world := Game.Planets.Make("ocean", 0, 42)
world
```
~ An ocean world of seed 42: its name, template, radius and sea. The same seed always gives the same world.

```proteas
var w := Game.Planets.Make("glacier", 0, 42)
[w.Radius, w.Sea, w.HeightAt(Vector3.UP)]
```
~ A glacier world's radius in metres, its sea and the ground's height above that radius under the north pole.

```proteas
for seed in [1, 2, 3]:
	var p = Game.Planets.Make("ocean", 0, seed)
	Game.show("%s: highest ground %d m" % [p.Name, p.Highest(300)[1]])
```
~ Three ocean worlds compared by their highest ground in 300 samples. Each line is printed with Game.show; with no game, the lines go to the page's output.

A planet's ground is a deterministic height field, which is why this works away from the world. This is the member that answers it:

::source res://scripts/proteas/api/planet.gd HeightAt | TPlanet.HeightAt: the ground's height under a direction from the planet's centre.

In a game, the same objects are live. These examples are safe to run anywhere, but they show the world you are in, so at the title they show zeros and empty lists:

```proteas
[Game.Player.Credits, Game.Player.CargoFree, Game.Ships.Count]
```
~ Your drachmas, the room in your hold, and how many other ships are here. At the title: 0, 0, 0.

Planned next: ships flown and spawned from code (`FlyTo`, `Spawn`), people sent somewhere (`WalkTo`, `Follow`), missions made from code, and planets regenerated in place from a new recipe.
