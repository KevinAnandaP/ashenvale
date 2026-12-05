extends Node
## Centralized AudioManager supporting JDSherbert UI SFX (.ogg) and all 24 curated
## Helton Yan Pixel Combat SFX groups (72 .wav variations) with volume settings.

const UI_SOUNDS: Dictionary = {
	"cursor": [
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 1.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 2.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 3.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 4.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 5.ogg",
	],
	"select": [
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Select - 1.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Select - 2.ogg",
	],
	"cancel": [
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cancel - 1.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cancel - 2.ogg",
	],
	"error": ["res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Error - 1.ogg"],
	"popup_open": ["res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Open - 1.ogg"],
	"popup_close": ["res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Close - 1.ogg"],
	"swipe": [
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Swipe - 1.ogg",
		"res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Swipe - 2.ogg",
	],
}

const SFX_PREFIXES: Dictionary = {
	"sword_swing": "DSGNMisc_MELEE-Sword Slash",
	"heavy_swing": "WHSH_MOVEMENT-Simple Whoosh",
	"hit_impact": "FGHTImpt_HIT-Smack",
	"crit_impact": "DSGNTonl_MELEE-Sword Critical",
	"parry": "DSGNMisc_MELEE-Sword Parry",
	"block": "DSGNMisc_MELEE-Sword Deflect",
	"bow_shoot": "DSGNMisc_PROJECTILE-High Whoosh",
	"fire_cast": "DSGNMisc_SKILL RELEASE-Fire Sphere",
	"fire_hit": "DSGNImpt_EXPLOSION-Fire Hit",
	"electric_cast": "DSGNTonl_SKILL RELEASE-Electric Sphere",
	"electric_hit": "DSGNImpt_EXPLOSION-Electric Hit",
	"spell_cast": "DSGNImpt_EXPLOSION-Magisplosion",
	"buff_aura": "MAGSpel_CAST-Aura Rise",
	"dodge": "DSGNMisc_MOVEMENT-Whoosh Sweep",
	"jump": "DSGNMisc_MOVEMENT-Jump Sparkle",
	"step_grass": "FEETMisc_STEP-Boots on Grass",
	"step_stone": "FEETMisc_STEP-Boots on Concrete",
	"coin": "DSGNTonl_USABLE-Magic Coin",
	"forge": "DSGNTonl_USABLE-Coin Spend",
	"chest_open": "DSGNTonl_USABLE-Magic Item",
	"heal": "MAGAngl_BUFF-Simple Heal",
	"level_up": "MAGAngl_BUFF-Buff Pickup",
	"enemy_death": "DSGNMisc_SKILL IMPACT-Dramatic Finish",
	"player_hurt": "FGHTImpt_HIT-Strong Punch",
}

var _ui_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	for key in UI_SOUNDS.keys():
		var paths: Array = UI_SOUNDS[key] as Array
		var ui_list: Array[AudioStream] = []
		for p_item in paths:
			var path: String = str(p_item)
			if ResourceLoader.exists(path):
				var s: AudioStream = load(path) as AudioStream
				if s != null:
					ui_list.append(s)
		if not ui_list.is_empty():
			_ui_cache[key] = ui_list

	for key in SFX_PREFIXES.keys():
		var prefix: String = str(SFX_PREFIXES[key])
		var list: Array[AudioStream] = []
		for idx in ["001", "002", "003"]:
			var path: String = "res://assets/audio/sfx/%s_HY_PC-%s.wav" % [prefix, idx]
			if ResourceLoader.exists(path):
				var s: AudioStream = load(path) as AudioStream
				if s != null:
					list.append(s)
		if not list.is_empty():
			_sfx_cache[key] = list


func get_loaded_counts() -> Vector2i:
	var ui_total: int = 0
	for key in _ui_cache.keys():
		var ulist: Array = _ui_cache[key] as Array
		ui_total += ulist.size()
	var sfx_total: int = 0
	for key in _sfx_cache.keys():
		var list: Array = _sfx_cache[key] as Array
		sfx_total += list.size()
	return Vector2i(ui_total, sfx_total)


func play_ui(key: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if not _ui_cache.has(key):
		return
	var list: Array = _ui_cache[key] as Array
	if list.is_empty():
		return
	var stream: AudioStream = list[randi() % list.size()] as AudioStream
	if stream == null:
		return
	var vol_gain: float = float(SaveManager.settings.get("master_volume", 0.9)) * float(SaveManager.settings.get("ui_volume", 0.85))
	var final_db: float = volume_db + linear_to_db(maxf(0.001, vol_gain))
	_play_stream(stream, final_db, pitch_scale)


func play_sfx(key: String, volume_db: float = -5.0, pitch_jitter: float = 0.08) -> void:
	play_sfx_pitched(key, volume_db, 1.0, pitch_jitter)


func play_sfx_pitched(key: String, volume_db: float = -5.0, base_pitch: float = 1.0, pitch_jitter: float = 0.06) -> void:
	if not _sfx_cache.has(key):
		return
	var list: Array = _sfx_cache[key] as Array
	if list.is_empty():
		return
	var chosen: AudioStream = list[randi() % list.size()] as AudioStream
	if chosen == null:
		return
	var vol_gain: float = float(SaveManager.settings.get("master_volume", 0.9)) * float(SaveManager.settings.get("sfx_volume", 0.9))
	var final_db: float = volume_db + linear_to_db(maxf(0.001, vol_gain))
	var pitch: float = maxf(0.25, base_pitch + randf_range(-pitch_jitter, pitch_jitter))
	_play_stream(chosen, final_db, pitch)


## Heavy multi-layered ground impact boom for Halberd Cleave, Ashen Runeblade Slam,
## War Axe Split, Warhammer Quake, and Iron Knuckles Slam!
func play_ground_slam(style: String = "heavy") -> void:
	play_sfx_pitched("player_hurt", -1.5, 0.58, 0.05)
	play_sfx_pitched("fire_hit", -5.0, 0.68, 0.05)
	if style == "hammer":
		play_sfx_pitched("enemy_death", -7.0, 0.72, 0.04)
	elif style == "fist":
		play_sfx_pitched("hit_impact", -4.5, 0.78, 0.05)
	else:
		# Halberd, Ashen Runeblade, War Axes — heavy earth thud + ringing steel cleave!
		play_sfx_pitched("crit_impact", -7.0, 0.76, 0.05)


## Animation-synced footstep with natural Left/Right cadence & Walk/Jog/Sprint weight.
func play_footstep(is_stone: bool, intensity: float = 0.8, is_left: bool = true) -> void:
	var key: String = "step_stone" if is_stone else "step_grass"
	var vol_db: float = lerpf(-16.5, -10.0, clampf(intensity, 0.0, 1.0))
	var base_p: float = (0.94 if is_left else 1.01) + lerpf(-0.04, 0.05, clampf(intensity, 0.0, 1.0))
	play_sfx_pitched(key, vol_db, base_p, 0.04)


func _play_stream(stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()
