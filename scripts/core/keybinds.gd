extends Node
## Every rebindable control (autoload "Keybinds"): its default keys and
## gamepad button, the player's own choices (Settings > Controls, saved in
## user://keybinds.cfg), all registered in Godot's InputMap so the game asks
## `Keybinds.pressed(event, "dock")` instead of naming a key.
##
## Each action has three slots: two keys and one gamepad input ("" = none).
## A slot is written "k:<key name>" (OS.get_keycode_string - with its
## modifiers: "k:Shift+D"; a key with modifiers matches only with exactly
## those held, a plain key only with none), "p:<joypad
## button>", "a:<axis><+|->" (a stick or trigger pushed that way) or "m:<mouse button>" (in a
## key slot, with its modifiers like a key's: "m:Ctrl+Right").
## The menu actions also feed Godot's own ui_* actions (Enter / pad A press a
## focused button, the arrows / D-pad move the focus), so every menu built of
## focusable controls gets keyboard and gamepad navigation.
##
## Menu navigation (this node, last in line for unhandled input): when a game
## menu that registered with register_menu() is open, the menu direction
## actions (WASD as well as the arrows / D-pad / left stick) move the focus
## between its controls - the first press focuses its first control - and
## menu_tab_prev / menu_tab_next switch its tabs (the menu's cycle_tab(dir)).
##
## The 3D game reads the held ones (forward, boost, up...) with Input.is_action_pressed
## and the presses with pressed() - CosmosShip, CosmosWalker, Cosmos.

signal changed

const FILE := "user://keybinds.cfg"
const DEADZONE := 0.3

## [id, group, label, [key 1, key 2, pad]]
const ACTIONS := [
	["menu_up", "Menus", "Up", ["k:W", "k:Up", "p:11"]],
	["menu_down", "Menus", "Down", ["k:S", "k:Down", "p:12"]],
	["menu_left", "Menus", "Left / less", ["k:A", "k:Left", "p:13"]],
	["menu_right", "Menus", "Right / more", ["k:D", "k:Right", "p:14"]],
	["menu_accept", "Menus", "Select / buy", ["k:Enter", "k:Space", "p:0"]],
	["menu_secondary", "Menus", "Secondary action / sell", ["k:Backspace", "", "p:2"]],
	["menu_back", "Menus", "Back / close", ["k:Escape", "", "p:1"]],
	["menu_tab_prev", "Menus", "Previous tab", ["k:Q", "", "p:9"]],
	["menu_tab_next", "Menus", "Next tab", ["k:E", "", "p:10"]],
	["undock", "Menus", "Undock (station menu)", ["k:Shift+D", "", "p:3"]],
	["trade_layer", "Menus", "Trade routes on the maps", ["k:T", "", "p:8"]],
	["sector_map", "Game", "Maps (Automaton)", ["k:M", "", ""]],
	["galaxy_map", "Game", "Galaxy map (Automaton)", ["k:G", "", ""]],
	["pause", "Ship and on foot", "Menu", ["k:Escape", "", "p:6"]],
	["pause_game", "Game", "Pause / resume (no menu)", ["k:P", "", ""]],
	["computer", "Ship and on foot", "Automaton", ["k:Tab", "", "p:4"]],
	["inventory", "Ship and on foot", "Inventory", ["k:I", "", ""]],
	["forward", "Ship and on foot", "Throttle up / walk forward", ["k:W", "k:Up", "a:5+"]],
	["back", "Ship and on foot", "Throttle down / walk back", ["k:S", "k:Down", "a:4+"]],
	["left", "Ship and on foot", "Roll left / walk left", ["k:A", "k:Left", ""]],
	["right", "Ship and on foot", "Roll right / walk right", ["k:D", "k:Right", ""]],
	["boost", "Ship and on foot", "Boost / run", ["k:Shift", "", "p:0"]],
	["up", "Ship and on foot", "Thrusters up / jump", ["k:R", "k:Space", ""]],
	["down", "Ship and on foot", "Thrusters down", ["k:F", "k:Ctrl", ""]],
	["strafe_left", "Ship and on foot", "Thrusters left / strafe left", ["k:Q", "", ""]],
	["use", "Ship and on foot", "Thrusters right / strafe right", ["k:E", "", ""]],
	["stop", "Ship and on foot", "Stop (throttle to zero)", ["k:X", "", "p:1"]],
	["centre", "Ship and on foot", "Centre the stick", ["k:C", "", ""]],
	["hyperion", "Ship and on foot", "Hyperion drive", ["k:J", "", "p:3"]],
	["hyperjump", "Ship and on foot", "Hyperdrive: jump to the targeted star (again: call it off)", ["k:Shift+J", "", ""]],
	["nav_prev", "Ship and on foot", "Navigation list: target the one above", ["k:BracketLeft", "", ""]],
	["nav_next", "Ship and on foot", "Navigation list: target the one below", ["k:BracketRight", "", ""]],
	["target", "Ship and on foot", "Target (nearest the middle)", ["k:T", "", "p:9"]],
	["land", "Ship and on foot", "Land / take off / ask a station for a pad / undock", ["k:L", "", "p:10"]],
	["dock", "Ship and on foot", "Ask a station for a landing pad", ["", "", ""]],
	["stand_up", "Ship and on foot", "Up from the pilot's seat", ["k:U", "", ""]],
	["attack", "Ship and on foot", "Fire / use what's in reach / reel in (held)", ["m:Left", "", ""]],
	["ship_call", "Ship and on foot", "Dismiss / recall your ship (on foot)", ["k:B", "", ""]],
	["tool", "Ship and on foot", "Rifle / terrain digger (on foot)", ["k:V", "", ""]],
	["crouch", "On foot", "Crouch / stand up", ["k:C", "", ""]],
	["prone", "On foot", "Lie flat / stand up", ["k:X", "", ""]],
	["reload", "On foot", "Reload the gun", ["k:R", "", ""]],
	["scan", "Ship and on foot", "Scanner: deposits and places round you (on foot)", ["k:Z", "", ""]],
	["drop", "Ship and on foot", "Set down / pick up a package (on foot)", ["k:H", "", ""]],
	["build_menu", "Ship and on foot", "Builder: its pieces, tier, style and paint (on foot)", ["k:N", "", ""]],
	["build_rotate", "Ship and on foot", "Builder: turn the piece", ["k:K", "m:Middle", ""]],
	["build_mode", "Ship and on foot", "Builder: build / demolish / upgrade / paint", ["k:O", "", ""]],
	["build_snap", "Ship and on foot", "Builder: snapping on / off", ["k:Shift+P", "", ""]],
	["lock", "Ship and on foot", "Lock / unlock a door or gate you built (on foot)", ["k:Y", "", ""]],
	["tutor", "Game", "Show / hide the tutorial's panel", ["k:F2", "", ""]],
	["event_log", "Game", "Open / fold the event log (on foot, the landing key too)", ["k:F3", "", ""]],
	["free_mouse", "Mouse", "Free the mouse (the cursor) / capture it again: this button clicked while right Ctrl is held (alone, freed: a picked asset's menu; a drag turns the camera)", ["m:Right", "", ""]],
	["pointer", "Mouse", "Free mouse: select (click), steer and look (hold and drag)", ["m:Left", "", ""]],
	["slot_1", "Toolbar", "Slot 1", ["k:1", "", ""]],
	["slot_2", "Toolbar", "Slot 2", ["k:2", "", ""]],
	["slot_3", "Toolbar", "Slot 3", ["k:3", "", ""]],
	["slot_4", "Toolbar", "Slot 4", ["k:4", "", ""]],
	["slot_5", "Toolbar", "Slot 5", ["k:5", "", ""]],
	["slot_6", "Toolbar", "Slot 6", ["k:6", "", ""]],
	["slot_7", "Toolbar", "Slot 7", ["k:7", "", ""]],
	["slot_8", "Toolbar", "Slot 8", ["k:8", "", ""]],
	["slot_9", "Toolbar", "Slot 9", ["k:9", "", ""]],
	["quicksave", "Game", "Quicksave", ["k:F5", "", ""]],
	["quickload", "Game", "Quickload", ["k:F9", "", ""]],
	["talos", "Game", "Open Talos", ["k:F8", "", ""]],
	["console", "Game", "Open the Proteas console and type in it (Esc gives the keys back)", ["k:QuoteLeft", "", ""]],
	["live_edit", "Game", "Live Editor: edit anything while the game runs", ["k:F10", "", ""]],
	["menu_bulk", "Menus", "Ten at a time (held with less / more)", ["k:Shift", "", ""]],
	# --- Everywhere: one key wherever you are (the game, its menus, Talos) ---
	["help", "Everywhere", "Help: the guide or the documentation at this screen's page", ["k:F1", "", ""]],
	["inspect", "Everywhere", "The developer menu at the mouse (the live Inspector)", ["m:Alt+Right", "", ""]],
	# --- The maps (the Automaton's map pages) ---
	["map_zoom_in", "Maps", "Zoom in", ["k:Equal", "k:Kp Add", ""]],
	["map_zoom_out", "Maps", "Zoom out", ["k:Minus", "k:Kp Subtract", ""]],
	["map_fit", "Maps", "Whole map / leave a town's plan", ["k:Home", "", ""]],
	# --- Browsing: the Archive, the file browser, Morpheas's asset browser ---
	["nav_back", "Browsing", "Back (the page or folder before)", ["k:Alt+Left", "m:Back", ""]],
	["nav_forward", "Browsing", "Forward", ["k:Alt+Right", "m:Forward", ""]],
	["files_up", "Browsing", "Up a folder", ["k:Backspace", "", ""]],
	["files_less", "Browsing", "The file name's number one less", ["k:Ctrl+Minus", "k:Ctrl+Kp Subtract", ""]],
	["files_more", "Browsing", "The file name's number one more", ["k:Ctrl+Equal", "k:Ctrl+Kp Add", ""]],
	# --- Patch Notes (the title screen's) ---
	["patch_page_next", "Patch Notes", "Next page", ["k:Right", "k:Space", ""]],
	["patch_page_prev", "Patch Notes", "Previous page", ["k:Left", "", ""]],
	["patch_next", "Patch Notes", "Next patch", ["k:Down", "", ""]],
	["patch_prev", "Patch Notes", "Previous patch", ["k:Up", "", ""]],
	["patch_replay", "Patch Notes", "Play the page's picture again", ["k:R", "", ""]],
	["patch_reload", "Patch Notes", "Read the patch files again", ["k:Ctrl+R", "", ""]],
	["patch_open", "Patch Notes", "Open the patch the page is about", ["k:Enter", "k:Kp Enter", ""]],
	["patch_tab", "Patch Notes", "Pages / code review", ["k:Tab", "", ""]],
	# --- Developer: the Live Editor (F10 in the game) ---
	["live_close", "Developer", "Live Editor: close", ["k:Escape", "", ""]],
	["live_save", "Developer", "Live Editor: save every edit", ["k:Ctrl+S", "", ""]],
	# --- Talos: in every tool ---
	["talos_back", "Talos", "Back: deselect, then leave the tool", ["k:Escape", "", ""]],
	["talos_save", "Talos", "Save", ["k:Ctrl+S", "", ""]],
	["talos_new", "Talos", "New (asset, model, clip, effect)", ["k:Ctrl+N", "", ""]],
	["talos_undo", "Talos", "Undo", ["k:Ctrl+Z", "", ""]],
	["talos_redo", "Talos", "Redo", ["k:Ctrl+Y", "k:Ctrl+Shift+Z", ""]],
	["talos_copy", "Talos", "Copy", ["k:Ctrl+C", "", ""]],
	["talos_paste", "Talos", "Paste", ["k:Ctrl+V", "", ""]],
	["talos_morpheas", "Talos", "Go to Morpheas", ["k:Ctrl+1", "", ""]],
	["talos_zoo", "Talos", "Go to the Zoo (the asset rooms)", ["k:F3", "", ""]],
	["talos_fx", "Talos", "Go to Effects", ["k:Ctrl+3", "k:F4", ""]],
	["talos_mesh", "Talos", "Go to Morpheas's modelling (ECurves)", ["k:F6", "", ""]],
	["talos_anim", "Talos", "Go to Animation", ["k:Ctrl+2", "k:F7", ""]],
	["talos_proteas", "Talos", "Go to Proteas (the game's code)", ["k:Ctrl+4", "", ""]],
	# --- Talos: Proteas ---
	["proteas_run", "Talos - Proteas", "Run (stops at breakpoints; continues a paused run)", ["k:F9", "", ""]],
	["proteas_run_plain", "Talos - Proteas", "Run without debugging (on the main thread)", ["k:Ctrl+Shift+F9", "", ""]],
	["proteas_pause", "Talos - Proteas", "Pause the debugged run", ["", "", ""]],
	["proteas_stop", "Talos - Proteas", "Stop the debugged run (program reset)", ["k:Ctrl+F2", "", ""]],
	["proteas_step_over", "Talos - Proteas", "Step over", ["k:F8", "", ""]],
	["proteas_step_into", "Talos - Proteas", "Step into (trace into)", ["k:Shift+F7", "", ""]],
	["proteas_step_out", "Talos - Proteas", "Step out (run until return)", ["k:Shift+F8", "", ""]],
	["proteas_to_cursor", "Talos - Proteas", "Run to the cursor", ["k:Shift+F4", "", ""]],
	["proteas_breakpoint", "Talos - Proteas", "Toggle a breakpoint on the caret's line", ["k:F5", "", ""]],
	["proteas_open", "Talos - Proteas", "Open a unit", ["k:Ctrl+O", "", ""]],
	["proteas_save_all", "Talos - Proteas", "Save all", ["k:Ctrl+Shift+S", "", ""]],
	["proteas_close", "Talos - Proteas", "Close the unit's tab", ["k:Ctrl+F4", "", ""]],
	["proteas_find_files", "Talos - Proteas", "Find in files", ["k:Ctrl+Shift+F", "", ""]],
	["proteas_goto_line", "Talos - Proteas", "Go to a line", ["k:Ctrl+G", "", ""]],
	["proteas_check", "Talos - Proteas", "Check the unit's syntax (compile it)", ["k:Ctrl+F9", "", ""]],
	# --- Talos: Animation ---
	["anim_play", "Talos - Animation", "Play / pause", ["k:Space", "", ""]],
	["anim_frame_prev", "Talos - Animation", "Previous frame", ["k:Left", "", ""]],
	["anim_frame_next", "Talos - Animation", "Next frame", ["k:Right", "", ""]],
	["anim_key_prev", "Talos - Animation", "Previous key", ["k:Ctrl+Left", "", ""]],
	["anim_key_next", "Talos - Animation", "Next key", ["k:Ctrl+Right", "", ""]],
	["anim_first", "Talos - Animation", "First frame", ["k:Home", "", ""]],
	["anim_last", "Talos - Animation", "Last frame", ["k:End", "", ""]],
	["anim_key", "Talos - Animation", "Key the bone", ["k:K", "", ""]],
	["anim_key_all", "Talos - Animation", "Key every bone", ["k:Shift+K", "", ""]],
	["anim_rotate", "Talos - Animation", "Turn the bone", ["k:R", "", ""]],
	["anim_move", "Talos - Animation", "Move the bone", ["k:G", "", ""]],
	["anim_reset_pose", "Talos - Animation", "Reset the pose not keyed yet", ["k:Alt+R", "", ""]],
	["anim_delete_keys", "Talos - Animation", "Delete keys", ["k:Delete", "k:Backspace", ""]],
	["anim_loop", "Talos - Animation", "Loop playback on / off", ["k:L", "", ""]],
	["anim_onion", "Talos - Animation", "Onion skin on / off", ["k:O", "", ""]],
	["anim_copy_pose", "Talos - Animation", "Copy the whole pose", ["k:Ctrl+Shift+C", "", ""]],
	["anim_view_front", "Talos - Animation", "Front view", ["k:Kp 1", "", ""]],
	["anim_view_side", "Talos - Animation", "Side view", ["k:Kp 3", "", ""]],
	["anim_view_top", "Talos - Animation", "Top view", ["k:Kp 7", "", ""]],
	["anim_axis_x", "Talos - Animation", "Posing: along / round X", ["k:X", "", ""]],
	["anim_axis_y", "Talos - Animation", "Posing: along / round Y", ["k:Y", "", ""]],
	["anim_axis_z", "Talos - Animation", "Posing: along / round Z", ["k:Z", "", ""]],
	# --- Talos: Effects ---
	["fx_replay", "Talos - Effects", "Play the effect again", ["k:Space", "", ""]],
	["fx_frame", "Talos - Effects", "Frame the effect", ["k:F", "", ""]],
	["fx_loop", "Talos - Effects", "Loop on / off", ["k:L", "", ""]],
	["fx_ground", "Talos - Effects", "Ground on / off", ["k:G", "", ""]],
	# --- Talos: the code (Morpheas's code) and the debugger ---
	["code_comment", "Talos - Code", "Comment / uncomment the lines", ["k:Ctrl+Slash", "k:Ctrl+Kp Divide", ""]],
	["code_find", "Talos - Code", "Find", ["k:Ctrl+F", "", ""]],
	["code_replace", "Talos - Code", "Find and replace", ["k:Ctrl+H", "", ""]],
	["code_outline", "Talos - Code", "Outline on / off", ["k:Ctrl+O", "", ""]],
	["code_duplicate", "Talos - Code", "Duplicate the lines", ["k:Ctrl+Shift+D", "", ""]],
	["code_lines_up", "Talos - Code", "Move the lines up", ["k:Alt+Up", "", ""]],
	["code_lines_down", "Talos - Code", "Move the lines down", ["k:Alt+Down", "", ""]],
	["code_wrap", "Talos - Code", "Word wrap on / off", ["k:Alt+Z", "", ""]],
	["code_definition", "Talos - Code", "Go to the definition", ["k:F12", "", ""]],
	["code_peek", "Talos - Code", "Peek the definition (a box under the line)", ["k:Alt+F12", "", ""]],
	["code_find_files", "Talos - Code", "Find in files", ["k:Ctrl+Shift+F", "", ""]],
	["debug_continue", "Talos - Code", "Debugger: run / continue", ["k:F5", "", ""]],
	["debug_stop", "Talos - Code", "Debugger: stop", ["k:Shift+F5", "", ""]],
	["debug_pause", "Talos - Code", "Debugger: pause", ["k:F8", "", ""]],
	["debug_breakpoint", "Talos - Code", "Debugger: breakpoint on / off", ["k:F9", "", ""]],
	["debug_step_over", "Talos - Code", "Debugger: step over", ["k:F10", "", ""]],
	["debug_to_cursor", "Talos - Code", "Debugger: run to the cursor", ["k:Ctrl+F10", "", ""]],
	["debug_step_into", "Talos - Code", "Debugger: step into", ["k:F11", "", ""]],
	["debug_step_out", "Talos - Code", "Debugger: step out", ["k:Shift+F11", "", ""]],
	# --- Talos: Morpheas ---
	["morpheas_assets", "Talos - Morpheas", "Asset browser", ["k:Ctrl+B", "", ""]],
	["morpheas_local", "Talos - Morpheas", "Local / global view", ["k:Kp Divide", "", ""]],
	["morpheas_bones", "Talos - Morpheas", "Bones on / off (a generated asset)", ["k:K", "", ""]],
	["morpheas_code", "Talos - Morpheas", "Code pane (Proteas beside the viewport) on / off", ["k:Ctrl+Shift+E", "", ""]],
	["morpheas_play", "Talos - Morpheas", "Play / pause its motion (a generated asset)", ["k:Space", "", ""]],
	["tex_fit", "Talos - Morpheas", "Texture: fit it in the view", ["k:F", "", ""]],
	["tex_tiling", "Talos - Morpheas", "Texture: tiled on / off", ["k:T", "", ""]],
	# --- Talos: ECurves (Morpheas's modelling) ---
	["ec_edit_mode", "Talos - ECurves", "Object mode / Edit mode", ["k:Tab", "", ""]],
	["ec_vertex", "Talos - ECurves", "Select vertices", ["k:1", "", ""]],
	["ec_edge", "Talos - ECurves", "Select edges", ["k:2", "", ""]],
	["ec_face", "Talos - ECurves", "Select faces", ["k:3", "", ""]],
	["ec_auto", "Talos - ECurves", "Select: auto", ["k:4", "", ""]],
	["ec_move", "Talos - ECurves", "Move", ["k:G", "", ""]],
	["ec_rotate", "Talos - ECurves", "Rotate", ["k:R", "", ""]],
	["ec_scale", "Talos - ECurves", "Scale", ["k:S", "", ""]],
	["ec_spherize", "Talos - ECurves", "Spherize", ["k:Alt+Shift+S", "", ""]],
	["ec_flatten", "Talos - ECurves", "Flatten", ["k:Alt+Shift+F", "", ""]],
	["ec_select_all", "Talos - ECurves", "Select all", ["k:A", "", ""]],
	["ec_deselect_all", "Talos - ECurves", "Select none", ["k:Alt+A", "", ""]],
	["ec_add_box", "Talos - ECurves", "Add a box", ["k:Shift+A", "", ""]],
	["ec_duplicate", "Talos - ECurves", "Duplicate", ["k:Shift+D", "", ""]],
	["ec_duplicate_linked", "Talos - ECurves", "Linked duplicate", ["k:Alt+D", "", ""]],
	["ec_separate", "Talos - ECurves", "Separate the selection into a new object", ["k:P", "", ""]],
	["ec_join", "Talos - ECurves", "Join the selected objects into one", ["k:Ctrl+J", "", ""]],
	["ec_delete", "Talos - ECurves", "Delete", ["k:X", "k:Delete", ""]],
	["ec_dissolve_loop", "Talos - ECurves", "Dissolve edge loop", ["k:Alt+X", "", ""]],
	["ec_collapse_ring", "Talos - ECurves", "Collapse edge ring", ["k:Alt+C", "", ""]],
	["ec_extrude", "Talos - ECurves", "Extrude", ["k:E", "", ""]],
	["ec_inset", "Talos - ECurves", "Inset", ["k:I", "", ""]],
	["ec_weld", "Talos - ECurves", "Merge vertices", ["k:M", "", ""]],
	["ec_merge_distance", "Talos - ECurves", "Merge by distance", ["k:Alt+M", "", ""]],
	["ec_select_island", "Talos - ECurves", "Select the material's island", ["k:L", "", ""]],
	["ec_loop_cut", "Talos - ECurves", "Loop cut", ["k:Ctrl+R", "", ""]],
	["ec_knife", "Talos - ECurves", "Knife", ["k:K", "", ""]],
	["ec_knife_through", "Talos - ECurves", "Knife through (the back too)", ["k:Shift+K", "", ""]],
	["ec_bevel", "Talos - ECurves", "Bevel edges", ["k:Ctrl+B", "", ""]],
	["ec_bridge", "Talos - ECurves", "Bridge edge loops", ["k:Ctrl+E", "", ""]],
	["ec_grid_fill", "Talos - ECurves", "Grid fill", ["k:Shift+F", "", ""]],
	["ec_subdivide", "Talos - ECurves", "Subdivide faces", ["k:Ctrl+Shift+D", "", ""]],
	["ec_edge_shape", "Talos - ECurves", "Edge shape: the next (straight, arc, curve, auto)", ["k:V", "", ""]],
	["ec_edge_sharp", "Talos - ECurves", "Edge sharp on / off", ["k:Shift+E", "", ""]],
	["ec_flip", "Talos - ECurves", "Flip normals", ["k:Alt+N", "", ""]],
	["ec_snap", "Talos - ECurves", "Snap enable on / off", ["k:Shift+Tab", "", ""]],
	["ec_curve_deform", "Talos - ECurves", "Curve deform", ["k:Alt+Shift+V", "", ""]],
	["ec_proportional", "Talos - ECurves", "Proportional editing on / off", ["k:O", "", ""]],
	["ec_falloff", "Talos - ECurves", "Proportional falloff: the next", ["k:Shift+O", "", ""]],
	["ec_connected", "Talos - ECurves", "Proportional: connected only", ["k:Alt+O", "", ""]],
	["ec_rename", "Talos - ECurves", "Rename", ["k:F2", "", ""]],
	["ec_frame_selected", "Talos - ECurves", "Frame the selection", ["k:F", "k:Kp Period", ""]],
	["ec_frame_all", "Talos - ECurves", "Frame all", ["k:Home", "", ""]],
	["ec_view_front", "Talos - ECurves", "Front view", ["k:Kp 1", "", ""]],
	["ec_view_back", "Talos - ECurves", "Back view", ["k:Ctrl+Kp 1", "", ""]],
	["ec_view_side", "Talos - ECurves", "Side view", ["k:Kp 3", "", ""]],
	["ec_view_side2", "Talos - ECurves", "Other side view", ["k:Ctrl+Kp 3", "", ""]],
	["ec_view_top", "Talos - ECurves", "Top view", ["k:Kp 7", "", ""]],
	["ec_view_bottom", "Talos - ECurves", "Bottom view", ["k:Ctrl+Kp 7", "", ""]],
	["ec_ortho", "Talos - ECurves", "Perspective / orthographic", ["k:Kp 5", "", ""]],
	["ec_save_as", "Talos - ECurves", "Save as", ["k:Ctrl+Shift+S", "", ""]],
	["ec_import", "Talos - ECurves", "Import a model", ["k:Ctrl+O", "", ""]],
	["ec_gizmo", "Talos - ECurves", "Gizmo on / off", ["k:Ctrl+G", "", ""]],
	["ec_maximize", "Talos - ECurves", "Maximise the view", ["k:Ctrl+M", "", ""]],
	["ec_left_panel", "Talos - ECurves", "Left panel on / off", ["k:Ctrl+BracketLeft", "", ""]],
	["ec_right_panel", "Talos - ECurves", "Right panel on / off", ["k:Ctrl+BracketRight", "", ""]],
	["ec_tpose", "Talos - ECurves", "T-pose on / off", ["k:Ctrl+T", "", ""]],
	["ec_weapons", "Talos - ECurves", "Weapons shown / hidden", ["k:Ctrl+W", "", ""]],
	["ec_annotate", "Talos - ECurves", "Annotate on / off (draw notes in the view)", ["k:Ctrl+Alt+D", "", ""]],
	["ec_screenshot", "Talos - ECurves", "Screenshot of the view (a picture saved)", ["k:Ctrl+F12", "", ""]],
	["ec_wire", "Talos - ECurves", "Wireframe on / off", ["k:Ctrl+Shift+W", "", ""]],
	# --- ECurves while an operation runs (moving, turning, scaling, a tool) ---
	["ec_axis_x", "Talos - ECurves operation", "Along / round X (again: free)", ["k:X", "", ""]],
	["ec_axis_y", "Talos - ECurves operation", "Along / round Y", ["k:Y", "", ""]],
	["ec_axis_z", "Talos - ECurves operation", "Along / round Z", ["k:Z", "", ""]],
	["ec_more", "Talos - ECurves operation", "More (sides, width)", ["k:Equal", "k:Kp Add", ""]],
	["ec_less", "Talos - ECurves operation", "Less (sides, width)", ["k:Minus", "k:Kp Subtract", ""]],
	["ec_radius_more", "Talos - ECurves operation", "Proportional radius bigger", ["k:PageUp", "", ""]],
	["ec_radius_less", "Talos - ECurves operation", "Proportional radius smaller", ["k:PageDown", "", ""]],
	# --- ECurves' Curve modelling tab (over ECurves' keys while it shows) ---
	["cv_line", "Talos - Curves", "Line", ["k:L", "", ""]],
	["cv_spline", "Talos - Curves", "Spline", ["k:P", "", ""]],
	["cv_polygon", "Talos - Curves", "Polygon", ["k:Shift+P", "", ""]],
	["cv_circle", "Talos - Curves", "Circle", ["k:C", "", ""]],
	["cv_arc", "Talos - Curves", "Arc", ["k:Shift+C", "", ""]],
	["cv_rect", "Talos - Curves", "Rectangle", ["k:Shift+R", "", ""]],
	["cv_separate", "Talos - Curves", "Separate the points", ["k:Y", "", ""]],
	["cv_connect", "Talos - Curves", "Connect two points", ["k:F", "", ""]],
	# --- ECurves: flying the view (the right mouse button held) ---
	["fly_forward", "Talos - ECurves flight", "Forward", ["k:W", "", ""]],
	["fly_back", "Talos - ECurves flight", "Back", ["k:S", "", ""]],
	["fly_left", "Talos - ECurves flight", "Left", ["k:A", "", ""]],
	["fly_right", "Talos - ECurves flight", "Right", ["k:D", "", ""]],
	["fly_up", "Talos - ECurves flight", "Up", ["k:E", "k:R", ""]],
	["fly_down", "Talos - ECurves flight", "Down", ["k:Q", "k:F", ""]],
	["fly_fast", "Talos - ECurves flight", "Four times as fast (held)", ["k:Shift", "", ""]],
]
## The menu actions that also drive Godot's ui_* (focus, buttons).
const UI_MIRROR := {"menu_accept": "ui_accept", "menu_back": "ui_cancel"}
## Left stick on the menu directions (always, besides the three slots).
const STICK := {"menu_up": "a:1-", "menu_down": "a:1+", "menu_left": "a:0-", "menu_right": "a:0+"}

var binds := {}          # id -> [3 slot strings]
var _menus: Array = []   # registered game menus (Controls), see register_menu


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS   # (menus run with the game paused)
	load_binds()


## Live reload: ACTIONS changed (a new script's constant - another array) - every binding read again and
## registered in the InputMap: the new actions with their defaults, the player's own choices kept. Cheap (one
## identity check): called before every look-up.
func heal() -> void:
	if not has_meta("acts") or not is_same(get_meta("acts"), ACTIONS):   # (one identity check: no walk over the actions)
		load_binds()


# --- The bindings -------------------------------------------------------------------

static func defaults(id: String) -> Array:
	for a in ACTIONS:
		if a[0] == id:
			return a[3].duplicate()
	return ["", "", ""]


static func label(id: String) -> String:
	for a in ACTIONS:
		if a[0] == id:
			return a[2]
	return id


func load_binds() -> void:
	set_meta("acts", ACTIONS)
	binds = {}
	for a in ACTIONS:
		binds[a[0]] = a[3].duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		for id in binds:
			var v = cfg.get_value("binds", id) if cfg.has_section_key("binds", id) else null
			if v is Array and v.size() == 3:
				binds[id] = v.map(func(s): return str(s))
	_apply()


func save_binds() -> void:
	var cfg := ConfigFile.new()
	for id in binds:
		if binds[id] != defaults(id):
			cfg.set_value("binds", id, binds[id])
	cfg.save(FILE)


## Bind `slot` (0, 1: keys; 2: pad) of `id` to `spec` ("" clears it).
func set_bind(id: String, slot: int, spec: String) -> void:
	binds[id][slot] = spec
	_apply()
	save_binds()


func reset(id := "") -> void:
	for a in ACTIONS:
		if id == "" or a[0] == id:
			binds[a[0]] = a[3].duplicate()
	_apply()
	save_binds()


## Other actions of the same group using `spec` (a clash to point out).
## The free mouse's own (only while it's free: never at once with the others).
const FREE_MOUSE_ONLY := ["pointer"]


func clashes(id: String, spec: String) -> Array:
	heal()
	if spec == "":
		return []
	if id in FREE_MOUSE_ONLY:
		return []
	var group := group_of(id)
	var out := []
	for a in ACTIONS:
		if a[0] != id and not a[0] in FREE_MOUSE_ONLY and spec in binds[a[0]] and contexts_meet(group, a[1]):
			out.append(a[0])
	return out


## The groups whose keys work at the same time (a key on two of them is a clash): the game's own groups
## together (flying and walking, the toolbar, the game's keys, the mouse); "Everywhere" with every group;
## "Talos" (every tool's keys) with each "Talos - <tool>"; a tool with the tools it runs inside (OVERLAPS).
## Any other group alone - the menus, the maps, each Talos tool: the game's E and ECurves' E aren't a clash.
const GAME_GROUPS := ["Ship and on foot", "Game", "Mouse", "Toolbar"]
const OVERLAPS := {"Talos - Code": ["Talos - Morpheas"]}

static func context_of(group: String) -> String:
	return "Game" if group in GAME_GROUPS else group


static func contexts_meet(g1: String, g2: String) -> bool:
	if g1 == "Everywhere" or g2 == "Everywhere":
		return true
	var c1 := context_of(g1)
	var c2 := context_of(g2)
	if c1 == c2:
		return true
	if (c1 == "Talos" and c2.begins_with("Talos - ")) or (c2 == "Talos" and c1.begins_with("Talos - ")):
		return true
	return c2 in OVERLAPS.get(c1, []) or c1 in OVERLAPS.get(c2, [])


static func group_of(id: String) -> String:
	for a in ACTIONS:
		if a[0] == id:
			return a[1]
	return ""


## Every group, in ACTIONS' order (the Controls page's).
static func groups() -> Array:
	var out := []
	for a in ACTIONS:
		if not a[1] in out:
			out.append(a[1])
	return out


## Puts every binding into the InputMap (and the ui_* mirrors).
func _apply() -> void:
	for a in ACTIONS:
		var id: String = a[0]
		if InputMap.has_action(id):
			InputMap.action_erase_events(id)
		else:
			InputMap.add_action(id, 0.5)
		var specs: Array = binds[id].duplicate()
		if STICK.has(id):
			specs.append(STICK[id])
		for s in specs:
			var ev := to_event(s)
			if ev:
				InputMap.action_add_event(id, ev)
	for id in UI_MIRROR:
		var ui: String = UI_MIRROR[id]
		# ui_accept keeps its own Enter / Space; add ours (pad A, a rebound key).
		for s in binds[id]:
			var ev := to_event(s)
			if ev and not InputMap.action_has_event(ui, ev):
				InputMap.action_add_event(ui, ev)
	changed.emit()


static func to_event(spec: String) -> InputEvent:
	if spec.length() < 3:
		return null
	var v := spec.substr(2)
	match spec[0]:
		"k":
			var code := OS.find_keycode_from_string(v)
			if code & KEY_CODE_MASK == KEY_NONE:
				return null
			var k := InputEventKey.new()
			k.keycode = code & KEY_CODE_MASK
			k.shift_pressed = code & KEY_MASK_SHIFT != 0
			k.ctrl_pressed = code & KEY_MASK_CTRL != 0
			k.alt_pressed = code & KEY_MASK_ALT != 0
			k.meta_pressed = code & KEY_MASK_META != 0
			return k
		"p":
			var b := InputEventJoypadButton.new()
			b.button_index = int(v) as JoyButton
			return b
		"a":
			var m := InputEventJoypadMotion.new()
			m.axis = int(v.left(-1)) as JoyAxis
			m.axis_value = -1.0 if v.ends_with("-") else 1.0
			return m
		"m":
			var parts := v.split("+")
			var btn: int = MOUSE_BUTTONS.find_key(parts[-1]) if MOUSE_BUTTONS.values().has(parts[-1]) else 0
			if btn == 0:
				return null
			var mb := InputEventMouseButton.new()
			mb.button_index = btn as MouseButton
			mb.ctrl_pressed = "Ctrl" in parts
			mb.shift_pressed = "Shift" in parts
			mb.alt_pressed = "Alt" in parts
			mb.meta_pressed = "Meta" in parts
			return mb
	return null


## The mouse buttons a binding can name (the wheel isn't one: it zooms).
const MOUSE_BUTTONS := {MOUSE_BUTTON_LEFT: "Left", MOUSE_BUTTON_RIGHT: "Right", MOUSE_BUTTON_MIDDLE: "Middle",
	MOUSE_BUTTON_XBUTTON1: "Back", MOUSE_BUTTON_XBUTTON2: "Forward"}


## The slot string for an input the player pressed ("" if it can't be bound).
static func spec_of(ev: InputEvent) -> String:
	if ev is InputEventKey and ev.pressed:
		var code: int = ev.keycode if ev.keycode != KEY_NONE else ev.physical_keycode
		if code == KEY_NONE or code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
			return ""   # (a modifier alone: wait for the key it goes with)
		return "k:" + OS.get_keycode_string(code | (ev.get_modifiers_mask() as int))
	if ev is InputEventMouseButton and ev.pressed and MOUSE_BUTTONS.has(ev.button_index):
		var mods := ""
		for m in [["Ctrl", ev.ctrl_pressed], ["Shift", ev.shift_pressed], ["Alt", ev.alt_pressed], ["Meta", ev.meta_pressed]]:
			if m[1]:
				mods += m[0] + "+"
		return "m:" + mods + MOUSE_BUTTONS[ev.button_index]
	if ev is InputEventJoypadButton and ev.pressed:
		return "p:%d" % ev.button_index
	if ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.6:
		return "a:%d%s" % [ev.axis, "+" if ev.axis_value > 0.0 else "-"]
	return ""


## Key names as read ("Kp 1" -> "Numpad 1", "BracketLeft" -> "[").
const KEY_WORDS := [["Kp ", "Numpad "], ["BracketLeft", "["], ["BracketRight", "]"], ["Slash", "/"], ["Equal", "="], ["Minus", "-"], ["Numpad Divide", "Numpad /"], ["Numpad Multiply", "Numpad *"], ["Numpad Add", "Numpad +"], ["Numpad Subtract", "Numpad -"], ["Numpad Period", "Numpad ."]]

const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L3", 8: "R3",
	9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}
const AXIS_NAMES := {"0-": "Left stick left", "0+": "Left stick right", "1-": "Left stick up", "1+": "Left stick down",
	"2-": "Right stick left", "2+": "Right stick right", "3-": "Right stick up", "3+": "Right stick down", "4+": "LT", "5+": "RT"}


## A slot as the player reads it ("W", "Enter", "RB", "RT"...).
static func spec_text(spec: String) -> String:
	if spec.length() < 3:
		return ""
	var v := spec.substr(2)
	match spec[0]:
		"k":
			for w in KEY_WORDS:
				v = v.replace(w[0], w[1])
			return v
		"m":   # ("Ctrl+Right click")
			return v + " click"
		"p":
			return PAD_NAMES.get(int(v), "Button %s" % v)
		"a":
			return AXIS_NAMES.get(v, "Axis %s" % v)
	return spec


## "W / Up" - an action's keys (and pad, with `pad`), for hints and tooltips.
func keys_text(id: String, pad := false) -> String:
	heal()
	var parts := []
	for i in 3:
		if i == 2 and not pad:
			break
		var t := spec_text(binds.get(id, ["", "", ""])[i])
		if t != "":
			parts.append(t)
	return " / ".join(parts)


## A shortcut named in a text that's shown later (a tooltip's keys - EditorIcons.tip(title, Keybinds.ref("talos_save"),
## ...), a hint): "{key:<id>}", put in as the binding of the moment by fill() - the tooltips (PinTips) fill
## theirs as they show, so a key rebound in Settings > Controls reads right at once.
static func ref(id: String) -> String:
	return "{key:%s}" % id


## `text` with each "{key:<id>}" as that action's keys now ("W / Up"), each "{key1:<id>}" as its first key
## alone ("W"); "unbound" when it has none.
func fill(text: String) -> String:
	for tag in ["{key:", "{key1:"]:
		var i := text.find(tag)
		while i >= 0:
			var j := text.find("}", i)
			if j < 0:
				break
			var id := text.substr(i + tag.length(), j - i - tag.length())
			var k := keys_text(id)
			if tag == "{key1:":
				k = k.get_slice(" / ", 0)
			if k == "":
				k = "unbound"
			text = text.substr(0, i) + k + text.substr(j + 1)
			i = text.find(tag, i + k.length())
	return text


## True on the press of `id` (no key repeat). A stick or trigger counts once
## each time it's pushed past half way (it must come back first: its motion
## events stream in all the while it's held).
func pressed(ev: InputEvent, id: String) -> bool:
	heal()
	if not InputMap.has_action(id):
		return false
	if ev is InputEventJoypadMotion:
		return _axis_press(ev, id)
	return ev.is_action_pressed(id, false, true)


## The same, allowing key repeat (menu movement: hold to keep moving).
func pressed_repeat(ev: InputEvent, id: String) -> bool:
	heal()
	if not InputMap.has_action(id):
		return false
	if ev is InputEventJoypadMotion:
		return _axis_press(ev, id)
	return ev.is_action_pressed(id, true, true)


## Like pressed_repeat, but held modifiers don't matter (Shift + a direction:
## a bigger step).
func pressed_loose(ev: InputEvent, id: String) -> bool:
	heal()
	if not InputMap.has_action(id):
		return false
	if ev is InputEventJoypadMotion:
		return _axis_press(ev, id)
	return ev.is_action_pressed(id, true, false)


var _latch := {}   # "<action>|<axis>" -> held past half way

func _axis_press(ev: InputEventJoypadMotion, id: String) -> bool:
	var key := "%s|%d" % [id, ev.axis]
	for e in InputMap.action_get_events(id):
		if e is InputEventJoypadMotion and e.axis == ev.axis:
			if signf(e.axis_value) == signf(ev.axis_value) and absf(ev.axis_value) >= 0.5:
				if _latch.get(key, false):
					return false
				_latch[key] = true
				return true
	return false


## A stick or trigger back near the middle: it can count again (_axis_press).
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadMotion and absf(ev.axis_value) < 0.35 and not _latch.is_empty():
		var tail := "|%d" % ev.axis
		for k in _latch:
			if k.ends_with(tail):
				_latch[k] = false


## Whether the keyboard is a text field's now (the Proteas console's input, a search box...): the game's held controls -
## read straight from Input (thrust, walking) - ignore it then (the user: "all keyboard input should go to the console").
func typing() -> bool:
	if not is_inside_tree():
		return false
	var f := get_viewport().gui_get_focus_owner()
	return (f is LineEdit or f is TextEdit) and f.is_visible_in_tree()


## The 1-9 toolbar slot this event presses (-1: none).
func slot_pressed(ev: InputEvent) -> int:
	for i in 9:
		if pressed(ev, "slot_%d" % (i + 1)):
			return i
	return -1


## The left stick, past the dead zone (zero otherwise), on any pad.
static func stick_vector() -> Vector2:
	for dev in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if v.length() > DEADZONE:
			return v.normalized() * inverse_lerp(DEADZONE, 1.0, minf(v.length(), 1.0))
	return Vector2.ZERO


static func pad_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


# --- Menu navigation ---------------------------------------------------------------

## A game menu (a Control) taking part in menu navigation while visible. It
## may have cycle_tab(dir: int) for the tab actions.
func register_menu(menu: Control) -> void:
	if not menu in _menus:
		_menus.append(menu)


## The open game menu on top (the last registered one visible), or null.
func active_menu() -> Control:
	for i in range(_menus.size() - 1, -1, -1):
		var m = _menus[i]
		if not is_instance_valid(m):
			_menus.remove_at(i)
		elif m.is_visible_in_tree():
			return m
	return null


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouse or (ev is InputEventKey and not ev.pressed):
		return
	var menu := active_menu()
	if menu == null or UI.esc_menu_open():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if pressed(ev, "menu_tab_prev") or pressed(ev, "menu_tab_next"):
		if menu.has_method("cycle_tab"):
			menu.cycle_tab(-1 if pressed(ev, "menu_tab_prev") else 1)
			get_viewport().set_input_as_handled()
		return
	var side := -1
	for d in [["menu_up", SIDE_TOP], ["menu_down", SIDE_BOTTOM], ["menu_left", SIDE_LEFT], ["menu_right", SIDE_RIGHT]]:
		if pressed_repeat(ev, d[0]):
			side = d[1]
	if side < 0:
		return
	get_viewport().set_input_as_handled()
	if focus == null or not menu.is_ancestor_of(focus) or not focus.is_visible_in_tree():
		var first := first_focusable(menu)
		if first:
			first.grab_focus()
		return
	var next := focus.find_valid_focus_neighbor(side)
	if next and next.is_visible_in_tree() and menu.is_ancestor_of(next):
		next.grab_focus()


## The first visible control in `root` that takes focus (depth first).
static func first_focusable(root: Node) -> Control:
	for c in root.get_children():
		if c is Control and not c.is_visible_in_tree():
			continue
		if c is Control and c.focus_mode != Control.FOCUS_NONE and not (c is Button and c.disabled):
			return c
		var f := first_focusable(c)
		if f:
			return f
	return null
