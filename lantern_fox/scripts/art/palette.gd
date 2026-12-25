extends RefCounted
## Colours and light of the twelve chapters, plus the colours shared by the whole game.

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

## One colour for each pair of flowers on an island.
const PETALS := [Color("ff86d0"), Color("ffc94a"), Color("7fa8ff")]
## The mark that twin stones share.
const TWIN := Color("ff9fd8")

## "tree" is the kind of tree that grows there (see Props.add_tree); "bed_a" and "bed_b" are
## the ground under the water where the usual sand would not stand out.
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
	{
		"key": "mushroom", "name": "蘑菇山谷",
		"sky_top": Color("8fcfc9"), "sky_mid": Color("dcefcf"), "sky_low": Color("fff0c4"),
		"sun": Color("fff6d8"), "sun_pos": Vector2(0.64, 0.1), "stars": 0.0,
		"cloud_light": Color("fffdf4"), "cloud_shade": Color("d3e2d0"), "cloud_cover": 0.52,
		"light": Color("fff1d0"), "light_energy": 0.53, "light_dir": Vector3(0.6, -1.0, -0.42),
		"ambient": Color("bfd8d2"), "ambient_energy": 0.37,
		"fog": Color("eaf3dc"),
		"grass_a": Color("b4d765"), "grass_b": Color("a6cb5a"), "grass_edge": Color("83a94a"),
		"soil_hi": Color("b98d74"), "soil_lo": Color("6d5064"), "root": Color("50405a"),
		"stone_a": Color("e2dccb"), "stone_b": Color("d2cbba"), "stone_lo": Color("918a8c"),
		"crown": [Color("f0705c"), Color("f5a04e"), Color("b57fdc")], "crown_hi": Color("ffe3c4"),
		"trunk": Color("f3e6cf"), "tree": "mushroom",
		"flowers": [Color("ff9f8a"), Color("fff1a8"), Color("ffffff"), Color("d3a8ff")],
		"water_deep": Color("2f9fc4"), "water_shallow": Color("7fe0e0"),
		"lantern_light": 0.5,
	},
	{
		"key": "snow", "name": "雪绒冰原",
		"sky_top": Color("7fa9e0"), "sky_mid": Color("c4dbf5"), "sky_low": Color("f6f3fb"),
		"sun": Color("ffffff"), "sun_pos": Vector2(0.28, 0.1), "stars": 0.0,
		"cloud_light": Color("ffffff"), "cloud_shade": Color("b8cdec"), "cloud_cover": 0.58,
		"light": Color("fff4e6"), "light_energy": 0.48, "light_dir": Vector3(0.62, -1.0, -0.4),
		"ambient": Color("a9c2ee"), "ambient_energy": 0.38,
		"fog": Color("e6eefb"),
		"grass_a": Color("f3f8ff"), "grass_b": Color("e2ecfa"), "grass_edge": Color("bcd0ea"),
		"soil_hi": Color("9db4d8"), "soil_lo": Color("566a9c"), "root": Color("3f4c7a"),
		"stone_a": Color("b9c4e4"), "stone_b": Color("a9b5d9"), "stone_lo": Color("66749f"),
		"crown": [Color("3f9088"), Color("4fa392"), Color("347d80")], "crown_hi": Color("f6fbff"),
		"trunk": Color("6d5560"), "tree": "pine",
		"flowers": [Color("bfe6ff"), Color("ffffff"), Color("e0d0ff"), Color("ffd9e6")],
		"water_deep": Color("2f7fc0"), "water_shallow": Color("9fe0f2"),
		"lantern_light": 0.7,
	},
	{
		"key": "flowers", "name": "百花云海",
		"sky_top": Color("8fc4f2"), "sky_mid": Color("f3dcee"), "sky_low": Color("fff1d6"),
		"sun": Color("fff7e0"), "sun_pos": Vector2(0.72, 0.1), "stars": 0.0,
		"cloud_light": Color("fffafc"), "cloud_shade": Color("e6cbe4"), "cloud_cover": 0.54,
		"light": Color("fff0dc"), "light_energy": 0.52, "light_dir": Vector3(-0.55, -1.0, -0.46),
		"ambient": Color("cfc4ee"), "ambient_energy": 0.37,
		"fog": Color("f6e6f2"),
		"grass_a": Color("cbb4f2"), "grass_b": Color("bfa6ec"), "grass_edge": Color("9b80cc"),
		"soil_hi": Color("a084c4"), "soil_lo": Color("5d4b8c"), "root": Color("463b70"),
		"stone_a": Color("f2ead9"), "stone_b": Color("e4dac8"), "stone_lo": Color("9c8fa0"),
		"crown": [Color("ffe07a"), Color("ff9fc0"), Color("fff3e0")], "crown_hi": Color("fffbe6"),
		"trunk": Color("8a6a72"),
		"flowers": [Color("fff07a"), Color("ffffff"), Color("ff9ac0"), Color("8fe0ff")],
		"water_deep": Color("3f90d0"), "water_shallow": Color("9fe0f0"),
		"lantern_light": 0.5,
	},
	{
		"key": "oasis", "name": "沙海绿洲",
		"sky_top": Color("5fb8e4"), "sky_mid": Color("bde4ea"), "sky_low": Color("ffecc2"),
		"sun": Color("fff3c0"), "sun_pos": Vector2(0.5, 0.08), "stars": 0.0,
		"cloud_light": Color("fffaf0"), "cloud_shade": Color("ecd3b4"), "cloud_cover": 0.48,
		"light": Color("ffeec8"), "light_energy": 0.56, "light_dir": Vector3(0.5, -1.0, -0.5),
		"ambient": Color("c8d4dc"), "ambient_energy": 0.36,
		"fog": Color("f8ead0"),
		"grass_a": Color("f4da94"), "grass_b": Color("eccf84"), "grass_edge": Color("cfa860"),
		"soil_hi": Color("dd9f66"), "soil_lo": Color("935a4a"), "root": Color("663f48"),
		"stone_a": Color("f6e6c6"), "stone_b": Color("e9d6b2"), "stone_lo": Color("a8846c"),
		"crown": [Color("58b06a"), Color("6fc070"), Color("479a68")], "crown_hi": Color("b4e68a"),
		"trunk": Color("9c7048"), "tree": "desert",
		"flowers": [Color("ff8f7a"), Color("ffd24f"), Color("ffffff"), Color("ff9fd0")],
		"water_deep": Color("1f97b8"), "water_shallow": Color("7fe4d8"),
		"bed_a": Color("c7b47e"), "bed_b": Color("bba772"),
		"lantern_light": 0.5,
	},
	{
		"key": "bamboo", "name": "听风竹林",
		"sky_top": Color("86c6b4"), "sky_mid": Color("d0ead0"), "sky_low": Color("f7f3d4"),
		"sun": Color("fffbe0"), "sun_pos": Vector2(0.34, 0.1), "stars": 0.0,
		"cloud_light": Color("fbfff6"), "cloud_shade": Color("c0d9c8"), "cloud_cover": 0.57,
		"light": Color("fff7d8"), "light_energy": 0.5, "light_dir": Vector3(-0.6, -1.0, -0.42),
		"ambient": Color("b4d6c4"), "ambient_energy": 0.37,
		"fog": Color("e2f0dc"),
		"grass_a": Color("92b86a"), "grass_b": Color("86ac60"), "grass_edge": Color("688d50"),
		"soil_hi": Color("ab8f6e"), "soil_lo": Color("5b5048"), "root": Color("453f42"),
		"stone_a": Color("d3d9cf"), "stone_b": Color("c3cabf"), "stone_lo": Color("7f8b86"),
		"crown": [Color("6fb457"), Color("8cc85f"), Color("55a05c")], "crown_hi": Color("d6f08a"),
		"trunk": Color("7fae4e"), "tree": "bamboo",
		"flowers": [Color("ffffff"), Color("ffe48a"), Color("ffc0cf"), Color("c8e8ff")],
		"water_deep": Color("2f8f9c"), "water_shallow": Color("8fdcc8"),
		"lantern_light": 0.6,
	},
	{
		"key": "volcano", "name": "暖焰火山",
		"sky_top": Color("3b2a5c"), "sky_mid": Color("a04f66"), "sky_low": Color("ffab6b"),
		"sun": Color("ffd9a0"), "sun_pos": Vector2(0.6, 0.24), "stars": 0.25,
		"cloud_light": Color("f2b09a"), "cloud_shade": Color("8a4a6c"), "cloud_cover": 0.52,
		"light": Color("ffd0a4"), "light_energy": 0.52, "light_dir": Vector3(-0.7, -0.9, -0.36),
		"ambient": Color("b592c8"), "ambient_energy": 0.4,
		"fog": Color("c87a76"),
		"grass_a": Color("9c8696"), "grass_b": Color("8f798b"), "grass_edge": Color("74607a"),
		"soil_hi": Color("7d5a6c"), "soil_lo": Color("43304e"), "root": Color("2e2340"),
		"stone_a": Color("ecc9b2"), "stone_b": Color("deb8a2"), "stone_lo": Color("8c6470"),
		"crown": [Color("f2693c"), Color("ffa03f"), Color("d94a45")], "crown_hi": Color("ffe27a"),
		"trunk": Color("4a3644"),
		"flowers": [Color("ffb03f"), Color("ff7a4a"), Color("ffe08a"), Color("ff9fb0")],
		"water_deep": Color("4a5fae"), "water_shallow": Color("8fb8e0"),
		"lantern_light": 1.1,
	},
	{
		"key": "crystal", "name": "水晶回廊",
		"sky_top": Color("16264e"), "sky_mid": Color("28598a"), "sky_low": Color("66b8c8"),
		"sun": Color("d6fbff"), "sun_pos": Vector2(0.7, 0.14), "stars": 0.6,
		"cloud_light": Color("86bcd8"), "cloud_shade": Color("2f5a8a"), "cloud_cover": 0.52,
		"light": Color("cfeaff"), "light_energy": 0.44, "light_dir": Vector3(0.5, -1.0, -0.5),
		"ambient": Color("6f9ad0"), "ambient_energy": 0.44,
		"fog": Color("3f7ca2"),
		"grass_a": Color("6cb4c0"), "grass_b": Color("60a7b5"), "grass_edge": Color("438598"),
		"soil_hi": Color("6b7cc0"), "soil_lo": Color("38407e"), "root": Color("282c5e"),
		"stone_a": Color("cfd9f6"), "stone_b": Color("bfcaec"), "stone_lo": Color("6272ac"),
		"crown": [Color("8fe6ff"), Color("c5a2ff"), Color("ff9fdc")], "crown_hi": Color("ffffff"),
		"trunk": Color("4a5c96"), "tree": "crystal",
		"flowers": [Color("9ff5ff"), Color("e0b8ff"), Color("ffffff"), Color("ffb7e6")],
		"water_deep": Color("1f5a9c"), "water_shallow": Color("6fd0e6"),
		"lantern_light": 1.5,
	},
	{
		"key": "galaxy", "name": "银河尽头",
		"sky_top": Color("140f3c"), "sky_mid": Color("46307e"), "sky_low": Color("b46ea8"),
		"sun": Color("ffe6ff"), "sun_pos": Vector2(0.26, 0.14), "stars": 1.0,
		"cloud_light": Color("b79ae0"), "cloud_shade": Color("4c3a86"), "cloud_cover": 0.53,
		"light": Color("e2d2ff"), "light_energy": 0.43, "light_dir": Vector3(-0.5, -1.0, -0.5),
		"ambient": Color("8a78d0"), "ambient_energy": 0.43,
		"fog": Color("6a4c96"),
		"grass_a": Color("9a90e6"), "grass_b": Color("8d82dc"), "grass_edge": Color("6a5fb8"),
		"soil_hi": Color("7a68c0"), "soil_lo": Color("382f74"), "root": Color("272056"),
		"stone_a": Color("e4dcff"), "stone_b": Color("d4caf6"), "stone_lo": Color("7c70ba"),
		"crown": [Color("ffd98a"), Color("ff9fd0"), Color("9fd8ff")], "crown_hi": Color("fffbe0"),
		"trunk": Color("5a4a8c"), "tree": "star",
		"flowers": [Color("fff0a0"), Color("ffb7f0"), Color("9ff5ff"), Color("ffffff")],
		"water_deep": Color("2c3a9a"), "water_shallow": Color("7fb0f0"),
		"lantern_light": 1.6,
	},
]


static func theme(chapter: int) -> Dictionary:
	return THEMES[clampi(chapter, 0, THEMES.size() - 1)]
