# Proteas - the game's own Smalltalk

# pt-start | Getting started

Proteas is the game's programming language: a Smalltalk that compiles to GDScript, the language the game is written in, **line for line** - each line of Proteas is one line of GDScript, and back. Every script of the game can be read and edited in it, new scripts can be written in it, and the game itself can be driven from it while it runs.

## pt-what | What Proteas is | keywords: Proteas, Smalltalk, GDScript, compile, line for line

Proteas reads like Smalltalk - you send messages to objects - but every construct of it is a construct of GDScript, so nothing is lost either way:

- `ship velocity length` is GDScript's `ship.velocity.length()`
- `Game give: 'ore' count: 5` is `Game.give("ore", 5)`
- `x > 2 ifTrue: [ ^x ]` is `if x > 2: return x`

Because the lines match, a breakpoint, an error or a line of the call stack points at the same line in both. Proteas lives in three places:

- **Talos > Proteas** (Ctrl+4 in Talos): every script of the game shown in Proteas, edited, saved, run and debugged - see [The editor](doc:pt-editor).
- **The console's Proteas tab** (the third icon of the console, bottom left in the game): a REPL - type Proteas, press Enter, see the answer - see [The REPL](doc:pt-repl).
- **.cpc files**: scripts written in Proteas from the start - see [Proteas files](doc:pt-files).

## pt-first | Your first lines | keywords: first, hello, try

Open the console's Proteas tab in the game and type:

- `Game credits` - Enter: your credits.
- `Game say: 'Hello from Proteas'` - a line in the event log.
- `Game give: 'ore' count: 3` - three ore in your hold.
- `| n := Game credits |` then on the next line `n * 2` - a variable that lasts between lines.
- `Game help` - everything Game can do.

# pt-language | The language

Proteas is message sends, blocks and a few declarations. Operators (+ - * / % == != < > <= >= and or not in is as) are GDScript's, with GDScript's precedence.

## pt-messages | Messages | keywords: message, send, unary, keyword, receiver, self, with

A message is sent to a receiver by writing the receiver, then the message:

- **Unary** (no arguments): `list size` is `list.size()`.
- **Keyword** (arguments): `list append: 5` is `list.append(5)`; `a f: x with: y` is `a.f(x, y)`. The names after the first keyword are for you, the reader - `Game give: 'ore' count: 5` and `Game give: 'ore' with: 5` compile alike, GDScript takes the arguments in order. The editor writes `with:`.
- **To yourself**: a keyword message without a receiver is a call of your own method - `fire: 3` is `fire(3)`. A unary one needs `self` - `self reload` is `reload()`. `(self) reload` - the brackets kept - is GDScript's explicit `self.reload()`.
- **Fields**: a dot with no spaces reads a field - `ship.velocity`, `pos.x`; `a[i]` indexes.
- **Brackets**: a keyword message used inside another expression is put in brackets - `(a min: b) + 1`. Proteas's brackets aren't GDScript's: they vanish when it compiles. Brackets that GDScript itself had round such a message show doubled, `((a min: b))`.
- **Constructors**: `Vector3 new: 1 with: 2 with: 3` is `Vector3(1, 2, 3)` (every built-in type: Vector2/3/4, Color, Rect2, Transform3D, Basis, Quaternion, AABB, the Packed arrays, int, float, str, bool...); `Foo new` is `Foo.new()`.
- **Statements** end with a full stop: `a := 1. b := 2.` A full stop before a closing bracket can be left out.

## pt-values | Values | keywords: string, number, array, dictionary, symbol, nil, node path, comment

- Strings in single quotes: `'hello'` - a quote inside one is doubled: `'it''s'`. A double quote inside needs nothing: `'say "hi"'`.
- Three quotes for long text over several lines: a `'''` that ends its line starts one; `t'''` starts one anywhere.
- Comments are in double quotes: `"a comment"` (GDScript's `# a comment`).
- Arrays in curly brackets, the items separated by full stops: `{1. 2. 3}` is `[1, 2, 3]`.
- Dictionaries: `#{'name' -> 'Ariadne'. 'age' -> 20}` is `{"name": "Ariadne", "age": 20}`.
- Symbols (GDScript's StringNames): `#fire` is `&"fire"`; node paths: `@'Ship/Hull'` is `^"Ship/Hull"`; `$Hull` and `%Unique` as in GDScript.
- `nil` is `null`; `true`, `false` as they are.
- Assignment is `:=` (GDScript's `=`); `+=`, `-=` and the rest as in GDScript.
- `^x` returns x (GDScript's `return x`); a bare `^` returns nothing.

## pt-variables | Variables and declarations | keywords: var, variable, declaration, type, const, static, signal, enum, property, set, get

- A variable is declared between bars: `| speed := 2.0 |` (GDScript's `var speed := 2.0`); typed: `| speed <float> = 2.0 |`; several on a line: `| a := 1 | | b := 2 |`.
- `static | count := 0 |` is a static variable; `const MAX := 10.` a constant.
- A property with its own setter and getter: `| view <Control> | [` then, indented, `set: v [ view := v ]` and `get [ ^view ]`, then `]`. Or naming methods: `| e := true | set: #set_e`.
- `signal hit: damage <int>.` declares a signal; `enum Mode {OFF. ON = 2}.` an enum.

## pt-blocks | Blocks and control | keywords: block, lambda, ifTrue, ifFalse, whileTrue, do, match, when, loop, if, for, while

A block is code in square brackets. Control is messages with blocks:

- **If**: `x > 0 ifTrue: [ ... ].` - with an else: `x > 0 ifTrue: [ ... ] ifFalse: [ ... ].` - an elif is `ifFalse:` followed by another condition: `a ifTrue: [ ... ] ifFalse: b ifTrue: [ ... ] ifFalse: [ ... ].`
- **For**: `list do: [:item | ... ].` (GDScript's `for item in list:`); typed: `list do: [:item <Node> | ... ].`
- **While**: `[n > 0] whileTrue: [ n -= 1 ].`
- **Match**: `x match: [ 1, 2 -> [ ... ]  _ -> [ ... ] ].` - patterns as GDScript's, a guard with `when:`.
- **Blocks as values** (GDScript's lambdas): `[:a :b | ^a + b]` is `func(a, b): return a + b`; typed `[:a <int> ^<int> | ^a * 2]`. Pass them to methods: `list map: [:v | ^v * 2]`, `Game after: 2 do: [ Game say: 'later' ]`.
- `pass`, `break`, `continue`, `breakpoint` as in GDScript; `await` too: `await (self get_tree create_timer: 1.0).timeout.`

## pt-methods | Methods and classes | keywords: method, func, static, abstract, class, subclass, extends, class_name, pragma, annotation, export

- A method is its selector and its block: `fire [ ... ]` is `func fire():`; with arguments `fire: n with: dir [ ... ]` is `func fire(n, dir):` - typed and with defaults: `fire: n <int> = 1 ^<void> [ ... ]` is `func fire(n: int = 1) -> void:`.
- `static count [ ... ]` is a static method; a method with no block - `<abstract> shape ^<void>.` - an abstract one.
- What a class is: pragmas at the top - `<extends: Node3D>`, `<class_name: Ship extends: Node3D>`, `<tool>`.
- Annotations are pragmas too: `<export>`, `<export_range: 0 with: 10>`, `<onready>` - on the line before the declaration, or before it on its line.
- Inner classes: `class Part [ ... ]`, or with a base: `Node3D subclass: #Part [ ... ]` (a base from a file: `'res://x.gd'.Inner subclass: #Part [ ... ]`).

## pt-gdscript | GDScript inside Proteas | keywords: GDScript, raw, backtick, kept as GDScript

When a line of a .gd file can't be shown in Proteas exactly, it stays GDScript: the line is shown between backticks - a backtick, the GDScript, a backtick at the line's end. Proteas compiles such a line as it is. Every line of every script is checked when a file is opened: its Proteas, compiled again, must give its GDScript again token for token - otherwise it's shown as GDScript. So viewing a file in Proteas never changes what the code does. Less than one line in a hundred of the game's code is kept this way.

# pt-tools | The tools

## pt-files | Proteas files (.cpc) | keywords: cpc, file, new script, compile

A .cpc file is a script written in Proteas. Saving one in Talos > Proteas also compiles it to the .gd beside it (the same name) - the file the game runs; the .cpc is listed in the editor in orange and its .gd hidden. Every other script of the game stays a .gd: shown in Proteas, and saved back as GDScript.

New (the + button in Proteas's header) makes a .cpc in the folder picked on the left, with a run method to start from. From code: a .cpc is compiled by `P compile_cpc: path` (with `const P := preload("res://scripts/proteas/proteas.gd")`).

## pt-editor | The editor | keywords: Talos, Proteas, editor, blocks, panels, Save, GDScript, Run, New, scripts, Find a script

Talos > Proteas (Ctrl+4): on the left every script of the game (Find a script filters them); in the middle the code, each block of it - a method with its comments, a class, the state, the constants - on a panel of its own in the look of Morpheas's right-click menu: the block's name in the label column on the left, the orange-to-blue gradient, the cut corners and lit brackets.

- **Save** (Ctrl+S): a .gd is written back as GDScript - the lines you didn't touch kept exactly as they were written, the lines you changed compiled; a .cpc is written and compiled to its .gd. Then the script is hot-reloaded into the running game: no restart.
- **GDScript** (the brackets button): the GDScript this compiles to, read only; again: back to Proteas.
- **Run** (F5): the script's run (or main) method called in the game; what it returns is printed under Output.
- A script that doesn't compile isn't saved: the line and the error show in the header.

## pt-debugger | The debugger | keywords: Debug, breakpoint, Continue, Step over, Step into, Step out, Stop, stack, locals, Output

Click the gutter beside a line for a breakpoint (again: off). **Debug** (Ctrl+F5) runs the script's run (or main) on a worker thread through the debugger's hooks: at a breakpoint it stops - the line lit, the call stack on the right (the innermost call first), the picked call's local variables under it. Then:

- **Continue** (F9): on to the next breakpoint.
- **Step over** (F10): the next line here.
- **Step into** (F11): into the call on this line.
- **Step out** (Shift+F11): back to the caller.
- **Stop** (Shift+F5): the run ended.

Prints, warnings and errors of the run show under Output with what it returned. A debugged script runs off the main thread: what it asks of Game waits for the main thread to do it, so the game keeps running while it's stopped. Touch the game's nodes through Game while debugging.

## pt-repl | The REPL | keywords: REPL, console, Proteas tab, Enter, history, workspace, variables

The console (bottom left in the game) has three tabs: the event log, the loading console and **Proteas**. Click its icon and type:

- **Enter** runs what you typed; its value is printed under it in blue, an error in red. **Shift+Enter** starts a new line.
- **Up / Down** bring back what you typed before.
- **Esc** gives the keys back to the game.
- A variable declared at the top - `| x := 10 |` - stays for the lines after it (the workspace): `x * 2` next time still knows x.
- `Game show: value` prints a value here from anywhere - a block run later, a script.

# pt-api | The Game API

Game is the game at a high level - in the REPL as it is, in a script with `const Game := preload("res://scripts/proteas/pt_game.gd")`. Every message is safe from any thread. `Game help` lists them in the game.

## pt-api-you | You and your ship | keywords: Game, credits, items, give, take, fuel, refuel, ship, hull, repair, walker, onFoot, position, player

- `Game player` - your data (credits, items, equipment, skills).
- `Game credits` - your credits; `Game giveCredits: 500` - more (fewer when negative).
- `Game items` - your cargo as item -> count; `Game count: 'ore'` - how many you hold; `Game itemIds` - every item there is.
- `Game give: 'ore' count: 5` - into your hold (as much as fits; answers how many); `Game take: 'ore' count: 2` - out of it (true when you had them).
- `Game fuel` (0 to 1), `Game refuel`.
- `Game ship` - your ship; `Game hull`; `Game repair` - hull and shield full.
- `Game walker` - you on foot; `Game onFoot`; `Game position` - where you are (metres).

## pt-api-world | The world | keywords: world, playing, system, systems, systemInfo, planets, planet, ships, find, findAll, group, inspect

- `Game world` - the game's root (nil at the title); `Game playing` - true in a game.
- `Game system` - the system you're in; `Game systems` - every system; `Game systemInfo: id` - its record.
- `Game planets` - this system's planets; `Game planet` - the one you're on or nearest; `Game ships` - the other ships here.
- `Game find: 'Hull*'` - the first node so named (* matches anything); `Game findAll: '*Tree*'` - all of them; `Game group: 'event_log'` - a group's nodes.
- `Game inspect: (Game ship)` - an object's properties, as text.

## pt-api-time | Time, talk and the rest | keywords: say, show, pause, resume, speed, after, every, cancel, cancelAll, shot, save, run, setting

- `Game say: 'Docked'` - a line in the event log; `Game say: 'Hit!' kind: 'danger'` - coloured (info, combat, danger, good, loot, mission, quest).
- `Game show: value` - printed in the Proteas tab.
- `Game pause`, `Game resume`; `Game speed: 0.25` - slow motion (1 normal).
- `Game after: 3 do: [ ... ]` - the block run once, 3 seconds on; `Game every: 1 do: [ ... ]` - every second; both answer a handle: `Game cancel: handle`, `Game cancelAll`.
- `Game shot: 'user://shots/'` - a screenshot; `Game save` - the game saved.
- `Game run: 'res://scripts/proteas/user/my_script.cpc'` - a script's run called.
- `Game setting: 'fov'` - a setting; `Game setting: 'fov' to: 80` - changed and applied.

# pt-reference | Reference

## pt-mapping | Proteas and GDScript side by side | keywords: mapping, table, translation, cheat sheet

Each pair: Proteas, then the GDScript it is.

- `a f` - `a.f()`
- `a f: x with: y` - `a.f(x, y)`
- `f: x` - `f(x)`;  `self f` - `f()`;  `(self) f` - `self.f()`
- `Vector3 new: 1 with: 2 with: 3` - `Vector3(1, 2, 3)`;  `Foo new` - `Foo.new()`
- `x := 1.` - `x = 1`;  `^x.` - `return x`
- `| x := 1 |` - `var x := 1`;  `| x <int> = 1 |` - `var x: int = 1`;  `static | x |` - `static var x`
- `const X := 1.` - `const X := 1`
- `{1. 2}` - `[1, 2]`;  `#{'a' -> 1}` - `{"a": 1}`
- `'text'` - `"text"`;  `#name` - `&"name"`;  `@'path'` - `^"path"`;  `nil` - `null`
- `"comment"` - `# comment`
- `c ifTrue: [ ... ] ifFalse: [ ... ].` - `if c: ... else: ...`
- `xs do: [:x | ... ].` - `for x in xs: ...`
- `[c] whileTrue: [ ... ].` - `while c: ...`
- `x match: [ 1 -> [ ... ] ].` - `match x: 1: ...`
- `[:a | ^a * 2]` - `func(a): return a * 2`
- `f: a with: b <int> = 2 ^<int> [ ... ]` - `func f(a, b: int = 2) -> int:`
- `static f [ ... ]` - `static func f():`
- `<export> | speed := 2.0 |` - `@export var speed := 2.0`
- `<class_name: Ship extends: Node3D>` - `class_name Ship extends Node3D`
- `Node subclass: #Part [ ... ]` - `class Part extends Node: ...`
- `signal hit: n <int>.` - `signal hit(n: int)`
- `enum E {A. B = 2}.` - `enum E { A, B = 2 }`
