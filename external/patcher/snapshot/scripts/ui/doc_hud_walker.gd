extends Node3D
## The least "you on foot" CosmosHud reads (DocHud's `hud:foot`): where it stands, not inside a ship, on the ground. No class name.

var deck = null
var on_ground := true
var planet = null
var jetting := false
var hp := 100.0
var shield := 60.0
