class_name DebugTools
extends Node
## Developer helpers, only active when the game is started with flags after `--`:
##   --level=N        start directly in level N (1-based)
##   --at=X           put the panda at tile column X
##   --shot=out.png   save a screenshot after a moment and quit  (--frames=N to wait longer)
##   --pause / --win  open the pause menu / jump straight to the level-complete panel
##   --touch          show the on-screen touch buttons on a desktop
##   --settings       open the settings panel on the title screen
##   --autoplay       let a simple bot play every level and report (see scripts/bot.gd)
##   --robot          call the helper robot at the start of every level and report
##   --robot-block    always offer the robot block
##   --power=N        start with a power-up (1 big, 2 throw, 3 glide, 4 rocket, 5 ice)
##   --selftest       run the scripted checks of scripts/selftest.gd and quit

var level: Level


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.debug.has("at"):
		var x := clampi(int(Game.debug.at), 0, level.cols - 1)
		for y in range(1, level.rows):
			if level.is_floor(x, y) and not level.is_solid(x, y - 1):
				level.player.teleport(Vector2(x * Level.T + Level.T * 0.5, y * Level.T))
				level._update_camera(0.0, true)
				break
	if Game.debug.has("pause"):
		level.toggle_pause.call_deferred()
	if Game.debug.has("win"):
		_win_soon()
	if Game.debug.has("selftest") and not SelfTest.running:
		Game.add_child(SelfTest.new())
	if Game.debug.has("autoplay"):
		var bot := Bot.new()
		bot.level = level
		level.add_child(bot)
	elif Game.debug.has("robot"):
		level.start_robot.call_deferred()


func _win_soon() -> void:
	await get_tree().create_timer(0.3).timeout
	level.gems = int(Game.debug.get("gems", "5"))
	level.player.teleport(level.goal.global_position + Vector2(-60, 0))
	level._win()
