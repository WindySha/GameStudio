class_name Item
extends Node2D
## Something that sits on the level grid and reacts when the panda touches it.
## The level keeps these in a cell lookup, so they need no per-frame processing.

enum Kind { STAR, GEM, HEART, SPRING, SPIKES, CHECKPOINT, GOAL, SIGN, POWER, CHEST }

var kind: Kind
## World-space rectangle that triggers the item.
var rect: Rect2
var active := true
## Gem number (0..2) or sign number.
var index := 0
var sprite: Sprite2D
var phase := 0.0
