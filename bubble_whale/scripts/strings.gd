extends RefCounted
## Every text of the game, in Chinese and English: "key": [中文, English].
## The words marked "say_" are spoken aloud (see voice.gd) as well as understood from
## the pictures; nothing in the game needs to be read.

const TABLE := {
	"title": ["泡泡小鲸", "Bubble Whale"],
	"subtitle": ["噗噗的泡泡海", "Pupu's Sea of Bubbles"],
	"play": ["开始", "Play"],
	"mode_adventure": ["小小冒险", "Little Adventure"],
	"mode_battle": ["泡泡对战", "Bubble Battle"],
	"age_adventure": ["4-6 岁", "Ages 4-6"],
	"age_battle": ["7-10 岁", "Ages 7-10"],
	"chapter1": ["晨光浅滩", "Sunny Shallows"],
	"chapter2": ["珊瑚花园", "Coral Garden"],
	"chapter3": ["星光深海", "Starlit Deep"],
	"name_pupu": ["噗噗", "Pupu"],
	"name_jelly": ["果冻", "Jelly"],
	"name_octo": ["墨墨", "Momo"],
	"name_crab": ["钳钳", "Kiki"],
	"kind_jelly": ["小水母", "the jellyfish"],
	"kind_octo": ["小章鱼", "the octopus"],
	"kind_crab": ["小螃蟹", "the crab"],
	"pick_friend": ["和谁一起玩？", "Who wants to play?"],
	"again": ["再来一次", "Let's play again"],
	"next": ["下一关", "Next"],
	"great": ["太棒了！", "Wonderful!"],
	"you_win": ["你赢啦！", "You did it!"],
	"paused": ["休息一下", "Taking a break"],
	"settings": ["设置", "Settings"],
	"music": ["音乐", "Music"],
	"sound": ["音效", "Sound"],
	"voice": ["语音", "Voice"],
	"language": ["语言", "Language"],
	"all_done": ["全部通关！", "All done!"],
	"ready": ["准备", "Ready"],
	"go": ["开始！", "Go!"],
	"stars": ["星星", "Stars"],

	"say_title": ["你好呀，我是小鲸噗噗！", "Hello! I'm Pupu the little whale!"],
	"say_modes": ["想玩哪一个？", "Which one shall we play?"],
	"say_adventure": ["小小冒险", "Little Adventure"],
	"say_battle": ["泡泡对战", "Bubble Battle"],
	"say_map": ["点一颗亮亮的泡泡，出发！", "Tap a shiny bubble and off we go!"],
	"say_friends": ["选一个朋友来比一比吧！", "Pick a friend to play with!"],
	"say_aim": ["按住，拖一拖，瞄准一样的泡泡，再松手！", "Hold, drag to aim at the same bubbles, and let go!"],
	"say_bank": ["试试打墙壁，泡泡会弹过去！", "Try the wall. The bubble bounces off it!"],
	"say_three": ["三个一样的碰在一起，就会啪啪啪！", "Three of a kind go pop, pop, pop!"],
	"say_hint": ["看这里，试试这边！", "Look here, try this way!"],
	"say_helper": ["别担心，小海星来帮忙啦！", "Don't worry, the little starfish is here to help!"],
	"say_bounce_pop": ["哇，弹得真漂亮！", "Wow, what a lovely bounce!"],
	"say_big": ["好大一串！", "What a big bunch!"],
	"say_level_done": ["全都打完啦，你真棒！", "All clear! You're amazing!"],
	"say_battle_start": ["准备，开始！", "Ready, go!"],
	"say_warn": ["有泡泡要过来啦，快消一消！", "Bubbles are coming! Pop some to stop them!"],
	"say_cancel": ["挡住啦！", "Blocked them!"],
	"say_send": ["送过去啦！", "Off they go!"],
	"say_win": ["你赢啦，太厉害了！", "You did it! Fantastic!"],
	"say_again": ["玩得真开心，再来一次吧！", "That was fun! Let's play again!"],
	"say_voice_on": ["我会说话啦！", "Now I can talk!"],
}


static func text(key: String, lang: String) -> String:
	var pair: Array = TABLE.get(key, [key, key])
	return pair[0] if lang == "zh" else pair[1]
