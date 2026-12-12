# Proteas - the game's own Smalltalk

# pt-start | Getting started

Proteas is the game's programming language: a Smalltalk that compiles to GDScript, the language the game is written in, **line for line** - each line of Proteas is one line of GDScript, and back. Every script of the game can be read and edited in it, new scripts can be written in it, and the game itself can be driven from it while it runs.

## pt-what | What Proteas is | keywords: Proteas, Smalltalk, GDScript, compile, line for line

Proteas is written in Pharo's syntax - you send messages to objects - but every construct of it is a construct of GDScript, so nothing is lost either way:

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
- `| n | n := Game credits.` then on the next line `n * 2` - a variable that lasts between lines.
- `Game help` - everything Game can do.

# pt-language | The language

Proteas is written in Pharo's syntax - Pharo is a modern Smalltalk - so it reads like any Smalltalk: messages sent to objects, blocks in square brackets, statements ending with a full stop, comments in double quotes. Under it is GDScript, construct for construct.

## pt-messages | Messages | keywords: message, send, unary, binary, keyword, receiver, self, with, field, perform, instVarNamed, precedence, brackets

A message is sent by writing its receiver, then the message. There are three kinds, and they bind in this order: unary first, then binary, then keyword.

- **Unary** (no arguments): `list size` is `list.size()`; they chain left to right: `ship velocity length` is `ship.velocity.length()`.
- **Binary** (an operator): `a + b`, `a * b`, `a < b`, `a = b` (GDScript's `==`), `a ~= b` (`!=`), and `-  /  %  **  <=  >=  <<  >>`. Binary messages read **left to right, all alike**: `2 + 3 * 4` is 20, not 14 - write `2 + (3 * 4)` for 14. Proteas writes the brackets this needs; GDScript gets back the ones its own precedence needs.
- **Keyword** (arguments): `list append: 5` is `list.append(5)`; `a f: x with: y` is `a.f(x, y)`. The names after the first keyword are for you, the reader: `Game give: 'ore' count: 5` and `Game give: 'ore' with: 5` compile alike (GDScript takes the arguments in order). Proteas writes `with:`. A keyword message inside another one goes in brackets: `(a min: b) max: c`.
- **Yourself**: `self fire: 3` is `fire(3)`, `self reload` is `reload()` - a method of your own. `(self) reload` (self in brackets) is GDScript's explicit `self.reload()`. `super ready` is `super.ready()`.
- **Fields or calls**: a unary message is a field when its name is one (a property of the game's or of Godot's, or a capitalised name like `Vector3 ZERO`), else a call: `ship position` is `ship.position`, `ship hull` is `ship.hull`, `list size` is `list.size()`. The list of field names is `data/proteas_fields.json`, made by tools/proteas_fields.gd. The other way round when you need it: `(a instVarNamed: #b)` is the field `a.b`, `(a perform: #b)` the call `a.b()`, and `(a perform: #b with: x)` is `a.b(x)`. Messages to `Game` are always calls.
- **Setting a field** is a keyword message: `ship position: Vector3 ZERO.` is `ship.position = Vector3.ZERO`; `(self) speed: 2.` is `self.speed = 2`.
- **Indexing**: `a at: i` is `a[i]`; `a at: i put: v.` is `a[i] = v`.
- **Constructors**: `Vector3 new: 1 with: 2 with: 3` is `Vector3(1, 2, 3)` (every built-in type: Vector2/3/4, Color, Rect2, Transform3D, Basis, Quaternion, AABB, the Packed arrays, int, float, bool...); `Foo new` is `Foo.new()`.
- **Statements** end with a full stop: `a := 1. b := 2.` A full stop before a closing bracket can be left out.

## pt-operators | Logic and the other operators | keywords: and, or, not, in, is, as, bitAnd, bitOr, negated, await, ifTrue, if else

GDScript's words become messages:

- `a and: [b]`, `a or: [b]` - `a and b`, `a or b` (the second part in a block: it runs only when needed).
- `a not` - `not a`; `x negated` - `-x`; `-5` is a number.
- `list includes: x` - `x in list`; `list excludes: x` - `x not in list`.
- `x isKindOf: Node3D` - `x is Node3D`; `x isNotKindOf: Node3D` - `x is not Node3D`; `x as: Node3D` - `x as Node3D`.
- `a bitAnd: b`, `a bitOr: b`, `a bitXor: b`, `a bitInvert` - `a & b`, `a | b`, `a ^ b`, `~a`.
- `signal await` - `await signal`: `self get_tree process_frame await.`
- `c ifTrue: [a] ifFalse: [b]` used as a value - `a if c else b`.
- `x := x + 1.` - Proteas has no `+=`: GDScript's `x += 1` shows this way (and compiles back to it).

## pt-values | Values | keywords: string, number, array, dictionary, symbol, nil, node path, comment, hex

- Strings in single quotes: `'hello'` - a quote inside one is doubled: `'it''s'`; a double quote needs nothing: `'say "hi"'`. A string may run over several lines. GDScript's escapes (`\n`, `\t`) are written as they are.
- Comments in double quotes: `"a comment"` (GDScript's `# a comment`).
- Numbers: `42`, `1.5`, `-3`, `1e-5`; hexadecimal `16rFF` (`0xFF`), binary `2r101` (`0b101`).
- Arrays in curly brackets, the items separated by full stops: `{1. 2. 3}` is `[1, 2, 3]`.
- Dictionaries: `{'name' -> 'Ariadne'. 'age' -> 20} asDictionary` is `{"name": "Ariadne", "age": 20}`; `{} asDictionary` is `{}`.
- Symbols (GDScript's StringNames): `#fire` is `&"fire"` (`#'two words'`); node paths: `'Ship/Hull' asNodePath` is `^"Ship/Hull"`.
- Nodes: `(self childNode: 'Hull')` is `$Hull`, `(self uniqueNode: 'Panel')` is `%Panel`.
- `nil` is `null`; `true`, `false` as they are.
- Assignment is `:=`. `^x` returns x; `^self` returns from a method with nothing (GDScript's bare `return`) - `^(self)` returns the object itself.

## pt-variables | Variables and declarations | keywords: var, variable, declaration, type, any, const, static, signal, enum, property, setter, getter, pragma

- A variable is declared between bars, then given its value: `| speed | speed := 2.0.` is `var speed := 2.0` (its type inferred). A type is a comment after the name: `| speed ":float" | speed := 2.0.` is `var speed: float = 2.0`; `":any"` keeps it untyped: `| speed ":any" | speed := 2.0.` is `var speed = 2.0`.
- Declarations take pragmas - words in angle brackets - before them: `<const> | MAX | MAX := 10.` is `const MAX := 10`; `<static> | count | count := 0.` a static variable; `<export> | speed | speed := 2.0.` is `@export var speed := 2.0`.
- A property with its own setter and getter: `| view ":Control" | [` then, indented, `Ship >> view: v [ <setter>` ... `]` and `Ship >> view [ <getter>` ... `]`, then `]`. Or naming methods: `<setter: #set_e getter: #get_e> | e | e := true.`
- `<signal: #hit>` declares a signal; with its arguments `<signal: #hit args: #('damage:int' 'from')>`.
- `<enum: #Mode values: #(#OFF #(#ON 2))>` is `enum Mode { OFF, ON = 2 }` (`nil` for an enum with no name).

## pt-blocks | Blocks and control | keywords: block, lambda, ifTrue, ifFalse, whileTrue, do, match, when, loop, if, elif, for, while, break, continue, halt

A block is code in square brackets. Control is messages with blocks:

- **If**: `x > 0 ifTrue: [ ... ].` - with an else: `x > 0 ifTrue: [ ... ] ifFalse: [ ... ].` - an elif is an ifTrue: inside the ifFalse: block, on its first line: `a ifTrue: [ ... ] ifFalse: [ b ifTrue: [ ... ] ifFalse: [ ... ] ].`
- **For**: `list do: [:item | ... ].` (GDScript's `for item in list:`); typed: `list do: [:item ":Node" | ... ].`
- **While**: `[n > 0] whileTrue: [ n := n - 1 ].`
- **Match**: `x match: [ 1, 2 -> [ ... ]. _ -> [ ... ] ].` - patterns as GDScript's, a guard with `when: [ condition ]` before the arrow.
- `self break.`, `self continue.`, `self halt.` (a breakpoint), `nil.` (GDScript's `pass`).
- **Blocks as values** (GDScript's lambdas): `[:a :b | a + b]` is `func(a, b): return a + b` - a block's last statement without a full stop is its value; with one it's only run. Typed: `[:a ":int" | "->int" a * 2]`. Pass them to methods: `list map: [:v | v * 2]`, `Game after: 2 do: [ Game say: 'later'. ]`.

## pt-methods | Methods and classes | keywords: method, func, static, abstract, class, subclass, extends, class_name, pragma, annotation, export, arg, returns

- Methods are written as Pharo's files write them: the class, `>>`, the selector and its block. `Ship >> fire [ ... ]` is `func fire():`; with arguments `Ship >> fire: n with: dir [ ... ]` is `func fire(n, dir):`. The class is the script's class_name, else its file's name.
- The method's pragmas, on its first line, say what GDScript says in the signature: `<arg: #n type: #int default: 1>` (a typed argument with a default; `infer:` for GDScript's `:=`) and `<returns: #void>`.
- `Ship class >> count [ ... ]` is a static method; `Ship >> shape [ <abstract> <returns: #void> ]` - an empty block - an abstract one.
- What a script is: pragmas at its top - `<extends: #Node3D>` (`<extends: 'res://scripts/x.gd'>`), `<class_name: #Ship extends: #Node3D>`, `<tool>`.
- Annotations are pragmas: `<export>`, `<export_range: 0 with: 10>`, `<onready>` - before a declaration, inside a method's first line, or on a line of their own.
- Inner classes: `Node3D subclass: #Part [ ... ]`; `nil subclass: #Part [ ... ]` for one with no base.

## pt-gdscript | GDScript inside Proteas | keywords: GDScript, raw, gdscript pragma, kept as GDScript

When a line of a .gd file can't be shown in Proteas exactly, it stays GDScript: `<gdscript: '...'>` - the line in a string. Proteas compiles such a line as it is. Every line of every script is checked when a file is opened: its Proteas, compiled again, must give its GDScript again token for token - otherwise it's shown as GDScript. So viewing a file in Proteas never changes what the code does. About one line in two hundred of the game's code is kept this way (a method named like one of Proteas's own words, a few rare forms).

# pt-tools | The tools

## pt-files | Proteas files (.cpc) | keywords: cpc, file, new script, compile

A .cpc file is a script written in Proteas. Saving one in Talos > Proteas also compiles it to the .gd beside it (the same name) - the file the game runs; the .cpc is listed in the editor in orange and its .gd hidden. Every other script of the game stays a .gd: shown in Proteas, and saved back as GDScript.

New .cpc (in the browser's toolbar) makes a .cpc in the picked package, with a run method to start from. From code: a .cpc is compiled by `P compile_cpc: path` (with `const P := preload("res://scripts/proteas/proteas.gd")`).

## pt-editor | The System Browser | keywords: Talos, Proteas, editor, browser, System Browser, packages, classes, protocols, methods, Senders, Implementors, References, Hierarchy, Save, GDScript, Run, New

Talos > Proteas (Ctrl+4) is a System Browser like Pharo's. Four panes run along the top. **Packages** are the folders under res://scripts. **Classes** are the scripts in the picked folder - .cpc files in colour, inner classes nested under their script; the Hierarchy toggle shows a class's superclasses (Godot's own classes too) and the game's scripts that extend it. **Protocols** are the code's own `# --- Name ---` section comments, plus "-- all --", instance variables, constants and signals; Class side keeps only the static methods. **Methods** lists the selectors.

Below the panes is the source: picking a method shows its lines and the comment above it; picking a class shows its definition - everything but its methods. The gutter shows the file's real line numbers.

- **Save** (Ctrl+S): your edit goes back into the whole file where it came from. A .gd is written back as GDScript - the lines you didn't touch kept exactly as written, the ones you changed compiled; a .cpc is written and compiled to its .gd. Then the script is hot-reloaded into the running game: no restart. Leaving an edit unsaved asks first.
- **Senders**, **Implementors**, **References**: who calls the picked method, who defines a method of that name, who uses the picked class; **Find class** and **Find method** with the search field. Results fill a list under the source - click one to go there.
- **New method**, **Remove method** (asks first), **Comment** (the class's `##` lines), and the **Debugger** column.
- **GDScript**: the GDScript this compiles to, read only; again: back to Proteas.
- **Run** (F5): the script's run (or main) method called in the game; what it returns is printed under Output.
- A script that doesn't compile isn't saved: the line and the error show.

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
- A variable declared at the top - `| x | x := 10.` - stays for the lines after it (the workspace): `x * 2` next time still knows x.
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

- `a f` - `a.f()`;  `a b` (b a field) - `a.b`
- `a f: x with: y` - `a.f(x, y)`
- `self f: x` - `f(x)`;  `self f` - `f()`;  `(self) f` - `self.f()`
- `(a perform: #f)` - `a.f()`;  `(a instVarNamed: #b)` - `a.b`
- `Vector3 new: 1 with: 2 with: 3` - `Vector3(1, 2, 3)`;  `Foo new` - `Foo.new()`
- `x := 1.` - `x = 1`;  `x := x + 1.` - `x += 1`;  `a b: 1.` - `a.b = 1`
- `a at: i` - `a[i]`;  `a at: i put: 1.` - `a[i] = 1`
- `^x.` - `return x`;  `^self.` - `return`;  `nil.` - `pass`
- `a = b`, `a ~= b` - `a == b`, `a != b`
- `a and: [b]`, `a or: [b]`, `a not` - `a and b`, `a or b`, `not a`
- `xs includes: x` - `x in xs`;  `x isKindOf: T` - `x is T`;  `x as: T` - `x as T`
- `c ifTrue: [a] ifFalse: [b]` (a value) - `a if c else b`
- `| x | x := 1.` - `var x := 1`;  `| x ":int" | x := 1.` - `var x: int = 1`;  `| x ":any" | x := 1.` - `var x = 1`
- `<const> | X | X := 1.` - `const X := 1`;  `<static> | x |` - `static var x`
- `{1. 2}` - `[1, 2]`;  `{'a' -> 1} asDictionary` - `{"a": 1}`
- `'text'` - `"text"`;  `#name` - `&"name"`;  `'path' asNodePath` - `^"path"`;  `nil` - `null`
- `(self childNode: 'Hull')` - `$Hull`;  `(self uniqueNode: 'Panel')` - `%Panel`
- `"comment"` - `# comment`
- `c ifTrue: [ ... ] ifFalse: [ ... ].` - `if c: ... else: ...`
- `xs do: [:x | ... ].` - `for x in xs: ...`
- `[c] whileTrue: [ ... ].` - `while c: ...`
- `x match: [ 1 -> [ ... ] ].` - `match x: 1: ...`
- `[:a | a * 2]` - `func(a): return a * 2`
- `Ship >> f: a with: b [ <arg: #b type: #int default: 2> <returns: #int>` - `func f(a, b: int = 2) -> int:`
- `Ship class >> f [` - `static func f():`
- `<export> | speed | speed := 2.0.` - `@export var speed := 2.0`
- `<extends: #Node3D>` - `extends Node3D`;  `<class_name: #Ship extends: #Node3D>` - `class_name Ship extends Node3D`
- `Node subclass: #Part [ ... ]` - `class Part extends Node: ...`
- `<signal: #hit args: #('n:int')>` - `signal hit(n: int)`
- `<enum: #E values: #(#A #(#B 2))>` - `enum E { A, B = 2 }`
- `<gdscript: '...'>` - a line kept as GDScript
