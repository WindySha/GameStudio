extends RefCounted
## Every word the game shows or says, in Chinese and English: key -> [zh, en].
## Texts that are only spoken start with "say_"; a list means "pick one".

const T := {
	"title": ["点点找不同", "Dotty's Spot\nthe Difference"],
	"subtitle": ["和小瓢虫点点一起，找一找哪里不一样", "Find what is different with Dotty the ladybug"],
	"map_title": ["选一幅画", "Pick a picture"],
	"for_parents": ["没有倒计时 · 点错不扣分 · 4 到 7 岁", "No timer · No penalty · Ages 4 to 7"],
	"all_done": ["全部找完啦！", "All found!"],

	"lv_farm": ["阳光农场", "Sunny Farm"],
	"lv_pond": ["小池塘", "Little Pond"],
	"lv_toys": ["玩具房", "Toy Room"],
	"lv_picnic": ["草地野餐", "Picnic"],
	"lv_forest": ["森林朋友", "Forest Friends"],
	"lv_seaside": ["海边沙滩", "Seaside"],
	"lv_undersea": ["海底世界", "Under the Sea"],
	"lv_kitchen": ["甜甜厨房", "Sweet Kitchen"],
	"lv_garden": ["小花园", "Garden"],
	"lv_snow": ["下雪天", "Snow Day"],
	"lv_space": ["太空旅行", "Space Trip"],
	"lv_birthday": ["生日派对", "Birthday Party"],
	"lv_market": ["热闹集市", "Market Day"],
	"lv_camp": ["星空露营", "Night Camp"],
	"lv_castle": ["童话城堡", "Fairy Castle"],

	"say_hello": ["你好呀，我是点点！我们一起来找不同吧！", "Hello, I'm Dotty! Let's spot the differences together!"],
	"say_map": ["选一幅你喜欢的画吧！", "Pick a picture you like!"],
	"say_intro": ["找一找，两幅画哪里不一样？", "Can you spot what's different?"],
	"say_demo": ["看到不一样的地方，就用手指点一点。", "When you see something different, tap it."],
	"say_found": [["太棒了！", "找到啦！", "真厉害！", "好眼力！", "就是这里！"], ["Great!", "You found it!", "Well done!", "Sharp eyes!", "That's it!"]],
	"say_one_left": ["只剩最后一个啦！", "Just one more to go!"],
	"say_hint": ["看看这里，仔细瞧一瞧。", "Take a look around here."],
	"say_calm": ["别着急，慢慢看。", "No rush. Take your time."],
	"say_win": ["全部找到啦！你真棒！", "You found them all! Wonderful!"],
	"say_all_done": ["所有的画都找完啦！你是找不同小能手！", "You finished every picture! You are a super spotter!"],
	"say_locked": ["先把前面的画找完吧。", "Let's finish the pictures before this one first."],
	"say_voice_on": ["我会说话啦。", "Voice is on."],
	"say_lang": ["我们说中文。", "Let's speak English."],
}


static func text(key: String, lang: String) -> String:
	var entry: Variant = T.get(key)
	if entry == null:
		return key
	var v: Variant = entry[0 if lang == "zh" else 1]
	if v is Array:
		return v[randi() % v.size()]
	return v
