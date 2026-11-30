extends RefCounted
## Colours and light of the four chapters, plus the colours shared by the whole game.

const INK := Color("23283f")
const CREAM := Color("fff6e0")
const GOLD := Color("ffd166")
const WARM := Color("ffb347")
const SPIRIT := Color("8ff2ff")
const SPIRIT_DEEP := Color("3fc7e8")
const ROSE := Color("ff8fab")
const LEAF := Color("7fd17a")
const NIGHT := Color("161b33")

const FOX := Color("f08a3c")
const FOX_DARK := Color("5a3a2e")
const FOX_CREAM := Color("fff1d8")
const SCARF := Color("2fb8ac")

## Signal colours of the mechanisms. Every colour also has its own symbol, so nobody has
## to tell them apart by colour alone.
const CHANNELS := [Color("ffc23d"), Color("5fd0ff"), Color("ff7fa8"), Color("9be564"), Color("c79bff")]
const CHANNEL_NAMES := ["金", "蓝", "粉", "绿", "紫"]

const THEMES := [
	{
		"key": "forest", "name": "晨露林地",
		"sky_top": Color("8fd0ee"), "sky_mid": Color("d2efe6"), "sky_low": Color("fde9bf"),
		"sun": Color("fff3cf"), "sun_pos": Vector2(0.76, 0.1), "stars": 0.0,
		"cloud_light": Color("ffffff"), "cloud_shade": Color("cfe3f2"), "cloud_cover": 0.5,
		"light": Color("fff0d2"), "light_energy": 0.52, "light_dir": Vector3(-0.55, -1.0, -0.5),
		"ambient": Color("b7d3ea"), "ambient_energy": 0.36,
		"fog": Color("e3f1ec"),
		"grass_a": Color("86d46c"), "grass_b": Color("78c962"), "grass_edge": Color("5fae58"),
		"soil_hi": Color("c99e6a"), "soil_lo": Color("7a5f58"), "root": Color("5b4b58"),
		"stone_a": Color("d9d3c4"), "stone_b": Color("c9c2b2"), "stone_lo": Color("8e8a8c"),
		"crown": [Color("5fbf6b"), Color("8ad66f"), Color("46a66e")], "crown_hi": Color("c4ee8a"),
		"trunk": Color("8a6248"),
		"flowers": [Color("ff9fbd"), Color("ffe27a"), Color("ffffff"), Color("c6a6ff")],
		"water_deep": Color("2f9fc4"), "water_shallow": Color("7fe0e0"),
		"lantern_light": 0.5,
	},
	{
		"key": "lake", "name": "镜湖水乡",
		"sky_top": Color("7fbff0"), "sky_mid": Color("c7e6fb"), "sky_low": Color("f3f8ff"),
		"sun": Color("ffffff"), "sun_pos": Vector2(0.3, 0.08), "stars": 0.0,
		"cloud_light": Color("ffffff"), "cloud_shade": Color("c3dcf3"), "cloud_cover": 0.56,
		"light": Color("fffaf0"), "light_energy": 0.54, "light_dir": Vector3(0.5, -1.0, -0.45),
		"ambient": Color("b9d9f5"), "ambient_energy": 0.37,
		"fog": Color("e6f3ff"),
		"grass_a": Color("7fd8b0"), "grass_b": Color("6fcda4"), "grass_edge": Color("4fae90"),
		"soil_hi": Color("e3e7ea"), "soil_lo": Color("8d9bb0"), "root": Color("5d6a8a"),
		"stone_a": Color("eef2f4"), "stone_b": Color("dfe6ea"), "stone_lo": Color("93a0b5"),
		"crown": [Color("ffb3cf"), Color("ffc9dd"), Color("ff98bd")], "crown_hi": Color("ffe6ee"),
		"trunk": Color("7d5a55"),
		"flowers": [Color("ffffff"), Color("ffd0e0"), Color("fff0a0"), Color("a8e0ff")],
		"water_deep": Color("2a90c8"), "water_shallow": Color("86e3ea"),
		"lantern_light": 0.5,
	},
	{
		"key": "canyon", "name": "流霞峡谷",
		"sky_top": Color("9f8fd8"), "sky_mid": Color("f6a98f"), "sky_low": Color("ffdca0"),
		"sun": Color("ffd9a0"), "sun_pos": Vector2(0.5, 0.22), "stars": 0.0,
		"cloud_light": Color("ffe3c8"), "cloud_shade": Color("e7a9b5"), "cloud_cover": 0.5,
		"light": Color("ffd2a0"), "light_energy": 0.56, "light_dir": Vector3(-0.8, -0.85, -0.3),
		"ambient": Color("c9a8dc"), "ambient_energy": 0.36,
		"fog": Color("f8c8a8"),
		"grass_a": Color("f0c865"), "grass_b": Color("e8bb58"), "grass_edge": Color("d09a48"),
		"soil_hi": Color("e58f62"), "soil_lo": Color("8a4f5c"), "root": Color("5d3a55"),
		"stone_a": Color("f0c9a8"), "stone_b": Color("e6b997"), "stone_lo": Color("a06a70"),
		"crown": [Color("f28c4a"), Color("f6b04e"), Color("e0663f")], "crown_hi": Color("ffd98a"),
		"trunk": Color("6f4a44"),
		"flowers": [Color("fff2c0"), Color("ff9e7a"), Color("ffffff"), Color("d98fd0")],
		"water_deep": Color("4a86c0"), "water_shallow": Color("a5d8e8"),
		"lantern_light": 0.8,
	},
	{
		"key": "night", "name": "星夜云顶",
		"sky_top": Color("131a44"), "sky_mid": Color("263a78"), "sky_low": Color("4a6aa6"),
		"sun": Color("dfe9ff"), "sun_pos": Vector2(0.22, 0.14), "stars": 1.0,
		"cloud_light": Color("8fa8e0"), "cloud_shade": Color("3a4c8c"), "cloud_cover": 0.52,
		"light": Color("b9ccff"), "light_energy": 0.4, "light_dir": Vector3(0.45, -1.0, -0.55),
		"ambient": Color("5d74c4"), "ambient_energy": 0.42,
		"fog": Color("3d5596"),
		"grass_a": Color("5aa7a6"), "grass_b": Color("4f9b9d"), "grass_edge": Color("3b7f8a"),
		"soil_hi": Color("7f8ac4"), "soil_lo": Color("454a86"), "root": Color("2f3266"),
		"stone_a": Color("a9b4e6"), "stone_b": Color("99a5da"), "stone_lo": Color("525a9a"),
		"crown": [Color("3f8f98"), Color("57a9a6"), Color("367a8c")], "crown_hi": Color("8fe0cf"),
		"trunk": Color("4c456e"),
		"flowers": [Color("9ff5ff"), Color("ffe9a0"), Color("ffb7f0"), Color("ffffff")],
		"water_deep": Color("26408f"), "water_shallow": Color("5f9fe0"),
		"lantern_light": 1.6,
	},
]


static func theme(chapter: int) -> Dictionary:
	return THEMES[clampi(chapter, 0, THEMES.size() - 1)]
