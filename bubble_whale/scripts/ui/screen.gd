extends Control
## What every screen has in common: it fills the window, builds its things once and
## lays them out again whenever the window changes (the phone is turned or unfolded).

const UI = preload("res://scripts/ui/ui.gd")
const Btn = preload("res://scripts/ui/btn.gd")
const Art = preload("res://scripts/view/art.gd")
const Backdrop = preload("res://scripts/view/backdrop.gd")
const SettingsRow = preload("res://scripts/ui/settings_row.gd")

var main: Node
## The window right now, see UI.metrics().
var m := {}
var layouts := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	build()
	get_viewport().size_changed.connect(relayout)
	Game.language_changed.connect(_on_language)
	relayout()


func relayout() -> void:
	m = UI.metrics(get_viewport())
	layouts += 1
	layout()


func _on_language() -> void:
	retext()
	relayout()


## Make the nodes (once).
func build() -> void:
	pass


## Put them where they belong for the window in `m`.
func layout() -> void:
	pass


## The language changed: set every text again.
func retext() -> void:
	pass


## The Android back button / Escape.
func on_back() -> void:
	pass
