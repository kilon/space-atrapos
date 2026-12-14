# Proteas - the game's own GDScript

# pt-start | Getting started

Proteas is the game's programming language: a dialect of GDScript, the language the game itself is written in. Every GDScript is valid Proteas, so every script of the game can be read and edited in it, new scripts - units - can be written in it, and the game can be driven from it while it runs. Its own files, `.cpc` ("Cyclic Proteas Code"), are made for live coding: save one and the running game takes the change at once.

## pt-what | What Proteas is | keywords: Proteas, GDScript, dialect, cpc, live coding, unit

- **The language** is GDScript, all of it: `var`, `func`, `class`, `signal`, `if` / `elif` / `else`, `for`, `while`, `match`, lambdas, `await`, static typing, annotations. Anything you know of GDScript works as it is.
- **A dialect**: Proteas may grow syntax of its own later (closer to Python); it would be translated to GDScript in one place, and GDScript would stay valid Proteas.
- **The game's API** is `Game` - your credits, cargo, ship, the world, time - written as GDScript calls: `Game.credits()`, `Game.give("ore", 5)`.
- **Three places to use it**: the console's Proteas tab (a REPL - type, Enter, see the value), Talos > Proteas (an IDE: units, the Object Inspector, the debugger), and `.cpc` files edited anywhere (the game compiles them when they change).

## pt-first | Your first lines | keywords: first, hello, try

Open the console in the game (bottom left), click the Proteas tab and type:

- `Game.credits()` - Enter: your credits.
- `Game.say("hello")` - a line in the event log.
- `var n := Game.items().size()` then `n * 2` - n lasts from one run to the next.
- `Game.help()` - everything Game can do.

# pt-language | The language

Proteas is GDScript: the engine's own documentation of GDScript is Proteas's too. What follows is what's special to the game.

## pt-units | Units and .cpc files | keywords: cpc, unit, file, compile, header, generated, gd, live, reload, watch

A **unit** is one script. A `.cpc` unit is Proteas source; beside it the game keeps the `.gd` it compiles to, which is what the game runs.

- **Compiling** writes `<name>.gd` next to `<name>.cpc`, with a first line saying it was generated - so its line numbers are the `.cpc`'s plus one. Never edit the `.gd`: the next save of the `.cpc` overwrites it (the IDE opens it read only).
- **Live**: saving a `.cpc` - in the IDE, or in any text editor outside the game (the game watches the files' times while it runs from the project) - compiles it and hot-reloads the `.gd` into the running game: objects made from it take the new code at once.
- **New units** come from Talos > Proteas (File > New unit): a template whose `run()` says hello and returns your credits.
- A unit uses Game through `const Game := preload("res://scripts/proteas/pt_game.gd")` (the template has it).
- A `.gd` of the game can be opened and edited in the IDE as well: saving it reloads it the same way.

## pt-live | Live coding rules | keywords: live, hot reload, member, variable, class_name, restart

The running game reloads changed scripts in place. Its objects keep their data, so:

- add new state to a living object through `set_meta` / `get_meta`, or a child node of its own, rather than a new member variable;
- don't remove member variables while the game runs;
- give a new unit no `class_name` - load it by its path (`load("res://...")`);
- code that builds something once should notice when it's stale and build again.

## pt-run | Running a unit | keywords: run, main, Run, F9, debug, worker, main thread

A unit can be run on its own: Proteas calls its `run()` (else its `main()`) and shows what it returns.

- **Run** (F9) runs it under the debugger, on a worker, when it has breakpoints; without breakpoints it runs on the main thread.
- **Run without debugging** (Ctrl+Shift+F9) always calls it on the main thread.
- From code: `Game.run("res://scripts/proteas/units/my_unit.cpc")`.
- Game's functions are safe from a worker: they wait for the main thread to do the work.

# pt-tools | The IDE

Talos > Proteas (Ctrl+4) is an IDE laid out like Delphi's and Lazarus's.

## pt-ide | The IDE's layout | keywords: Talos, Proteas, IDE, menu, speed buttons, toolbar, Project Manager, Structure, Code Explorer, tabs, Messages, layout

- **The menu bar**: File (New unit, Open, Save, Save all, Revert, Close), Edit (Undo, Redo, Cut, Copy, Paste, Select all, Toggle comment), Search (Find, Replace, Find in files, Go to line, Go to definition), View (show or hide the side panes, word wrap), Project (refresh, Check syntax, Compile all units) and Run.
- **The speed buttons** under it: New unit, Open, Save, Save all; Run, Pause, Stop; Step over, Step into, Step out, Run to cursor, Toggle breakpoint.
- **The Project Manager** (left, top): every folder and script under res://scripts. `.cpc` units are in colour with Proteas's icon; a `.gd` made from one is dimmed. Double-click a file to open it; the folder picked is where New unit puts its file.
- **The Structure view** (left, bottom): the open unit's class (and what it extends), its signals, enums, constants, variables and functions, and its inner classes with theirs. Click one to go to it.
- **The source editor** (centre): a tab a unit (an asterisk while unsaved).
- **The Object Inspector** (right) and **the Messages and the debugger** (below the source): their own pages.

## pt-editor | The source editor | keywords: editor, tabs, highlighting, folding, line numbers, completion, Code Insight, parameters, hint, definition, Ctrl+click, F12, find, replace, find in files, comment

- GDScript's colours, line numbers, code folding, matching brackets, the current line lit, indent guides, several carets (Alt+click).
- **Code Insight**: completion as you type - this unit's variables and functions, the project's classes, the engine's classes and, after a dot, their members (a local whose type is written or made with `.new()` included); after `Game.` the Game API. Ctrl+Space asks for it. Inside a call the line shows the function's parameters.
- **Go to definition**: Ctrl+click a name, or F12 with the caret on it - across the project's scripts.
- **Find** (Ctrl+F) and **Replace** (Ctrl+H): a bar under the source (regular expressions, case, whole words). **Find in files** (Ctrl+Shift+F): every line of the scripts with a text in it, in the Messages - click one to go there. **Go to line** (Ctrl+G).
- Ctrl+/ comments the lines (or uncomments them), Ctrl+Shift+D duplicates them, Alt+Up / Alt+Down move them.
- **Save** (Ctrl+S), **Save all** (Ctrl+Shift+S), **Close** (Ctrl+F4). Saving checks the unit's syntax: errors go to the Messages and the gutter, and a unit that doesn't compile isn't reloaded into the game.

## pt-inspector | The Object Inspector | keywords: Object Inspector, inspector, properties, events, signals, handler, connect, scene tree, node, live

The inspector looks at the running game.

- **The scene tree** on top: every node of the game, branches opened as you expand them (the reload button reads it again). Pick a node to inspect it.
- **Properties**: each of the node's properties and its value now, read again every second. Click a value to change it - a tick for true / false, else a GDScript value (`3`, `0.5`, `"text"`, `Vector3(1, 2, 3)`, `Color(1, 0, 0)`) - and Enter sets it on the running node.
- **Events**: the node's signals and what each is connected to. **Double-click one** and Proteas writes a handler into the open unit - `func _on_<node>_<signal>(<its arguments>) -> void:` - saves and reloads the unit, and connects the signal to it: on the node itself if it runs that unit, else on one above it that does, else on an object of the unit made for it. The connection lasts while the game runs; to keep it, connect it in your code (in `_ready`, say).

## pt-debugger | Messages and the debugger | keywords: Messages, debugger, breakpoint, Run, Pause, Stop, Program reset, Step over, Step into, Trace into, Step out, Run until return, Run to cursor, stack, variables, watches, console, output

- **Messages**: compile errors (click one for its line), search hits, what runs return.
- **Breakpoints**: click the gutter beside a line, or F5 on the caret's line. The Breakpoints tab gives each a condition (it stops only when the expression is true) and the hit to stop at.
- **Run** (F9) with breakpoints runs the unit on a worker and stops at them: the line is lit, and the tabs below show the **Stack** (click a frame), its **Variables** (objects, arrays and dictionaries open), the **Watches** (expressions evaluated at each stop), a **Console** (an expression at the paused frame) and the run's **Output** (its prints and errors).
- From a stop: **Run** (F9) goes on, **Step over** (F8), **Trace into** (Shift+F7), **Run until return** (Shift+F8), **Run to cursor** (Shift+F4 - also starts a run that stops at the caret's line), **Pause** stops a running unit at its next statement, **Program reset** (Ctrl+F2) ends it.
- Every key can be changed in Settings > Controls ("Talos - Proteas").

## pt-repl | The REPL | keywords: REPL, console, Proteas tab, Enter, history, workspace, variables, tilde, completion, auto-complete

The console (bottom left in the game) has three tabs: the event log, the loading console and **Proteas**. Click its icon, or press **~** (the key under Esc) to open it ready to type - it grows to twice its width and three times its height while you type, and every key is its own - and type GDScript:

- **Enter** runs what you typed; the last line's value, if it's an expression, is printed under it in blue, an error in red. **Shift+Enter** starts a new line.
- **Up / Down** bring back what you typed before.
- **Esc** gives the keys back to the game.
- **Names complete as you type**: after a dot, or two letters into a name, a list shows what fits - Game's functions and objects (`Game.`, `Game.Player.`), your workspace variables and their members, the engine's classes; **Enter** or **Tab** picks one, **Ctrl+Space** asks for the list.
- A `var` at the top level - `var x := 10` - stays for the runs after it (the workspace): `x * 2` next time still knows x.
- Blocks work as in a script: `for i in 3:` then the indented lines under it.
- `Game.show(value)` prints a value here from anywhere - a function run later, a unit.

# pt-api | The Game API

Game is the game at a high level - in the REPL as it is, in a unit with `const Game := preload("res://scripts/proteas/pt_game.gd")`. Every function is safe from any thread. `Game.help()` lists them in the game.

## pt-api-you | You and your ship | keywords: Game, credits, items, give, take, fuel, refuel, ship, hull, repair, walker, onFoot, position, player

- `Game.player()` - your data (credits, items, equipment, skills).
- `Game.credits()` - your credits; `Game.giveCredits(500)` - more (fewer when negative).
- `Game.items()` - your cargo as item -> count; `Game.count("ore")` - how many you hold; `Game.itemIds()` - every item there is.
- `Game.give("ore", 5)` - into your hold (as much as fits; returns how many); `Game.take("ore", 2)` - out of it (true when you had them).
- `Game.fuel()` (0 to 1), `Game.refuel()`.
- `Game.ship()` - your ship; `Game.hull()`; `Game.repair()` - hull and shield full.
- `Game.walker()` - you on foot; `Game.onFoot()`; `Game.position()` - where you are (metres).

## pt-api-world | The world | keywords: world, playing, system, systems, systemInfo, planets, planet, ships, find, findAll, group, inspect

- `Game.world()` - the game's root (null at the title); `Game.playing()` - true in a game.
- `Game.system()` - the system you're in; `Game.systems()` - every system; `Game.systemInfo(id)` - its record.
- `Game.planets()` - this system's planets; `Game.planet()` - the one you're on or nearest; `Game.ships()` - the other ships here.
- `Game.find("Hull*")` - the first node so named (* matches anything); `Game.findAll("*Tree*")` - all of them; `Game.group("event_log")` - a group's nodes.
- `Game.inspect(Game.ship())` - an object's properties, as text.

## pt-api-time | Time, talk and the rest | keywords: say, show, pause, resume, speed, after, every, cancel, cancelAll, shot, save, run, setting

- `Game.say("Docked")` - a line in the event log; `Game.say("Hit!", "danger")` - coloured (info, combat, danger, good, loot, mission, quest).
- `Game.show(value)` - printed in the Proteas tab.
- `Game.pause()`, `Game.resume()`; `Game.speed(0.25)` - slow motion (1 normal).
- `Game.after(3, func(): Game.say("later"))` - the function run once, 3 seconds on; `Game.every(1, func(): ...)` - every second; both return a handle: `Game.cancel(handle)`, `Game.cancelAll()`.
- `Game.shot("user://shots/")` - a screenshot; `Game.save()` - the game saved.
- `Game.run("res://scripts/proteas/units/my_unit.cpc")` - a unit's run called.
- `Game.setting("fov")` - a setting; `Game.setting("fov", 80)` - changed and applied.

## pt-api-objects | The game as objects (Delphi style) | keywords: Delphi, object, property, TPlayer, TShip, TShips, TPlanet, TPlanets, TMission, TMissions, TNpc, TNpcs, TGalaxy, TSystem, Player, Ship, Ships, Planet, Planets, Missions, NPCs, Universe, Make, HeightAt, Credits

Besides its functions, Game hands out the game as objects, the way Delphi does: classes named with a T (TPlayer, TShip, TPlanet...), properties you read and set as if they were fields, and methods named as verbs. Code Insight completes them after a dot, and `Game.api()` prints every member of every class. This API is a first draft: it will grow.

- `Game.Player` (TPlayer): `Credits` and `Fuel` (0 to 1) you can set - `Game.Player.Credits += 100` - and `Cargo`, `CargoFree`, `Skills`, `Stamina`, `OnFoot`, `Position`; `Give(id, n)`, `Take(id, n)`, `Has(id)`, `Count(id)`, `Equip(id)`, `Reputation(empire)`, `ChangeReputation(empire, n)`.
- `Game.Ship` (TShip, yours): `Hull` and `Shield` you can set, `HullMax`, `ShieldMax`, `Position`, `Velocity`, `Speed`, `Name`, `Kind`, `Empire`; `Repair()`, `Damage(n)`, `DistanceTo(other)`.
- `Game.Ships` (TShips, the others here): `Count`, `Items`, `Item(i)`, `Near(metres)`, `Nearest`, `OfEmpire(e)`, `OfKind(k)` - each a TShip: `Game.Ships.Nearest.Damage(20)`.
- `Game.Planet` and `Game.Planets` (TPlanet, TPlanets): a planet's `Name`, `Kind`, `Template`, `Variation`, `Seed`, `Radius`, `Sea`, `Look`, `Position`; `HeightAt(direction)`, `SurfaceAt(direction)`, `Altitude(point)`, `Profile(n)`, `Highest(n)`. `Game.Planets.Make("terran", 0, 42)` makes a planet from its recipe alone, without flying there - its ground answers at once: `Game.Planets.Make("terran", 0, 42).HeightAt(Vector3.UP)`. `Game.Planets.Templates` lists the recipes.
- `Game.Missions` (TMissions): `Active`, `Count`, `DockedAt`, `Offers`, `OffersAt(station)`, `Find(text)` - each a TMission: `Title`, `Description`, `Kind`, `Empire`, `Reward`, `Progress`, `Active`, `CanTurnIn`; `Accept()`, `Abandon()`, `TurnIn()`.
- `Game.NPCs` (TNpcs): `Count`, `Items`, `Citizens`, `Hostile`, `Near(metres)`, `Nearest`, `OfRole(role)`, `Find(name)` - each a TNpc: `Name`, `Role`, `Model`, `Weapon`, `Health` (you can set it), `HealthMax`, `Dead`, `Position`; `Say(text)`, `Damage(n)`, `Heal()`.
- `Game.Universe` (TGalaxy): `Current`, `Systems`, `System(id)`, `Find(name)`, `Empires`, `EmpireName(e)`, `Relation(a, b)`, `AtWar(a, b)`, `Allied(a, b)`, `Owner(system)` - each system a TSystem: `Name`, `Owner`, `OwnerName`, `Star`, `Pirates`, `Neighbours`, `Planets`.

Planned next: ships flown and spawned from code (`FlyTo`, `Spawn`), people sent somewhere (`WalkTo`, `Follow`), missions made from code, and planets regenerated in place from a new recipe.
