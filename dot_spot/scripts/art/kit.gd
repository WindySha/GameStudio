extends RefCounted
## Every kind of thing a picture can contain, by name.

const Pen = preload("res://scripts/art/pen.gd")
const Animals = preload("res://scripts/art/kit_animals.gd")
const Nature = preload("res://scripts/art/kit_nature.gd")
const Things = preload("res://scripts/art/kit_things.gd")


## Draws one thing around (0, 0) with the pen's current transform. False = unknown kind.
static func draw(pen: Pen, kind: String, p: Dictionary) -> bool:
	return Animals.draw(pen, kind, p) or Nature.draw(pen, kind, p) or Things.draw(pen, kind, p)
