extends Node
## Centralized audio manager.
## - UI sounds: JDSherbert's Ultimate UI SFX Pack (.ogg)
## - Combat & world SFX: Helton Yan's Pixel Combat (.wav) with 3 randomized variations per action.

const UI_SOUNDS: Dictionary = {
	"cursor": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cursor - 1.ogg",
	"select": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Select - 1.ogg",
	"cancel": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Cancel - 1.ogg",
	"error": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Error - 1.ogg",
	"popup_open": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Open - 1.ogg",
	"popup_close": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Popup Close - 1.ogg",
	"swipe": "res://assets/audio/ui/JDSherbert - Ultimate UI SFX Pack - Swipe - 1.ogg",
}

const GAME_SFX_VARIATIONS: Dictionary = {
	"sword_swing": [
		"res://assets/audio/sfx/DSGNMisc_MELEE-Sword Slash_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNMisc_MELEE-Sword Slash_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNMisc_MELEE-Sword Slash_HY_PC-003.wav",
	],
	"heavy_swing": [
		"res://assets/audio/sfx/WHSH_MOVEMENT-Simple Whoosh_HY_PC-001.wav",
		"res://assets/audio/sfx/WHSH_MOVEMENT-Simple Whoosh_HY_PC-002.wav",
		"res://assets/audio/sfx/WHSH_MOVEMENT-Simple Whoosh_HY_PC-003.wav",
	],
	"hit_impact": [
		"res://assets/audio/sfx/FGHTImpt_HIT-Smack_HY_PC-001.wav",
		"res://assets/audio/sfx/FGHTImpt_HIT-Smack_HY_PC-002.wav",
		"res://assets/audio/sfx/FGHTImpt_HIT-Smack_HY_PC-003.wav",
	],
	"crit_impact": [
		"res://assets/audio/sfx/DSGNTonl_MELEE-Sword Critical_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNTonl_MELEE-Sword Critical_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNTonl_MELEE-Sword Critical_HY_PC-003.wav",
	],
	"spell_cast": [
		"res://assets/audio/sfx/DSGNImpt_EXPLOSION-Magisplosion_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNImpt_EXPLOSION-Magisplosion_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNImpt_EXPLOSION-Magisplosion_HY_PC-003.wav",
	],
	"dodge": [
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Whoosh Sweep_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Whoosh Sweep_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Whoosh Sweep_HY_PC-003.wav",
	],
	"jump": [
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Jump Sparkle_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Jump Sparkle_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNMisc_MOVEMENT-Jump Sparkle_HY_PC-003.wav",
	],
	"coin": [
		"res://assets/audio/sfx/DSGNTonl_USABLE-Magic Coin_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNTonl_USABLE-Magic Coin_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNTonl_USABLE-Magic Coin_HY_PC-003.wav",
	],
	"forge": [
		"res://assets/audio/sfx/DSGNTonl_USABLE-Coin Spend_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNTonl_USABLE-Coin Spend_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNTonl_USABLE-Coin Spend_HY_PC-003.wav",
	],
	"heal": [
		"res://assets/audio/sfx/MAGAngl_BUFF-Simple Heal_HY_PC-001.wav",
		"res://assets/audio/sfx/MAGAngl_BUFF-Simple Heal_HY_PC-002.wav",
		"res://assets/audio/sfx/MAGAngl_BUFF-Simple Heal_HY_PC-003.wav",
	],
	"level_up": [
		"res://assets/audio/sfx/MAGAngl_BUFF-Buff Pickup_HY_PC-001.wav",
		"res://assets/audio/sfx/MAGAngl_BUFF-Buff Pickup_HY_PC-002.wav",
		"res://assets/audio/sfx/MAGAngl_BUFF-Buff Pickup_HY_PC-003.wav",
	],
	"enemy_death": [
		"res://assets/audio/sfx/DSGNMisc_SKILL IMPACT-Dramatic Finish_HY_PC-001.wav",
		"res://assets/audio/sfx/DSGNMisc_SKILL IMPACT-Dramatic Finish_HY_PC-002.wav",
		"res://assets/audio/sfx/DSGNMisc_SKILL IMPACT-Dramatic Finish_HY_PC-003.wav",
	],
	"player_hurt": [
		"res://assets/audio/sfx/FGHTImpt_HIT-Strong Punch_HY_PC-001.wav",
		"res://assets/audio/sfx/FGHTImpt_HIT-Strong Punch_HY_PC-002.wav",
		"res://assets/audio/sfx/FGHTImpt_HIT-Strong Punch_HY_PC-003.wav",
	],
}

var _ui_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	for key in UI_SOUNDS:
		var path: String = UI_SOUNDS[key]
		if ResourceLoader.exists(path):
			_ui_cache[key] = load(path)

	for key in GAME_SFX_VARIATIONS:
		var streams: Array[AudioStream] = []
		for path in GAME_SFX_VARIATIONS[key]:
			if ResourceLoader.exists(path):
				var s := load(path) as AudioStream
				if s != null:
					streams.append(s)
		if not streams.is_empty():
			_sfx_cache[key] = streams


func play_ui(key: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if not _ui_cache.has(key):
		return
	var stream: AudioStream = _ui_cache[key] as AudioStream
	if stream != null:
		_play_stream(stream, volume_db, pitch_scale)


func play_sfx(key: String, volume_db: float = -5.0, pitch_jitter: float = 0.08) -> void:
	if not _sfx_cache.has(key):
		return
	var streams: Array = _sfx_cache[key]
	if streams.is_empty():
		return
	var chosen: AudioStream = streams[randi() % streams.size()] as AudioStream
	if chosen == null:
		return
	var pitch: float = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	_play_stream(chosen, volume_db, pitch)


func _play_stream(stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()
