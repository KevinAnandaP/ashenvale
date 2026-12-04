extends Node
## Centralized AudioManager supporting JDSherbert UI SFX (.ogg) and all 24 curated
## Helton Yan Pixel Combat SFX groups (72 .wav variations) with volume settings.

const UI_SOUNDS: Dictionary = {
	"cursor": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 1.ogg",
	"select": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Select - 1.ogg",
	"cancel": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cancel - 1.ogg",
	"error": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Error - 1.ogg",
	"popup_open": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Open - 1.ogg",
	"popup_close": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Close - 1.ogg",
	"swipe": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Swipe - 1.ogg",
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
		var path: String = str(UI_SOUNDS[key])
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path) as AudioStream
			if s != null:
				_ui_cache[key] = s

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
	var sfx_total: int = 0
	for key in _sfx_cache.keys():
		var list: Array = _sfx_cache[key] as Array
		sfx_total += list.size()
	return Vector2i(_ui_cache.size(), sfx_total)


func play_ui(key: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if not _ui_cache.has(key):
		return
	var stream: AudioStream = _ui_cache[key] as AudioStream
	if stream == null:
		return
	var vol_gain: float = float(SaveManager.settings.get("master_volume", 0.9)) * float(SaveManager.settings.get("ui_volume", 0.85))
	var final_db: float = volume_db + linear_to_db(maxf(0.001, vol_gain))
	_play_stream(stream, final_db, pitch_scale)


func play_sfx(key: String, volume_db: float = -5.0, pitch_jitter: float = 0.08) -> void:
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
	var pitch: float = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	_play_stream(chosen, final_db, pitch)


func _play_stream(stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()
