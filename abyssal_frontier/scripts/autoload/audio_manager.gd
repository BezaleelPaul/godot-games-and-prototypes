extends Node
## Audio manager: music, ambience and pooled one-shot SFX.

const MUSIC := {
	"menu": "res://assets/audio/ambient_menu.ogg",
	"dive": "res://assets/audio/ambient_dive.ogg",
	"boss": "res://assets/audio/music_boss.ogg",
	"kaiju": "res://assets/audio/music_kaiju.ogg",
	"domain": "res://assets/audio/music_domain.ogg",
	"victory": "res://assets/audio/music_victory.ogg",
	"story": "res://assets/audio/music_story.ogg",
}

const SFX := {
	"click": "res://assets/audio/ui_click.wav",
	"hover": "res://assets/audio/ui_hover.wav",
	"deny": "res://assets/audio/ui_deny.wav",
	"upgrade": "res://assets/audio/upgrade.wav",
	"fire": "res://assets/audio/torpedo.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"hit": "res://assets/audio/hit.wav",
	"damage": "res://assets/audio/damage.wav",
	"pickup": "res://assets/audio/pickup.wav",
	"ore": "res://assets/audio/ore_break.wav",
	"shard": "res://assets/audio/shard.wav",
	"sonar": "res://assets/audio/sonar.wav",
	"boost": "res://assets/audio/boost.wav",
	"interact": "res://assets/audio/interact.wav",
	"alarm": "res://assets/audio/alarm.wav",
	"roar": "res://assets/audio/boss_roar.wav",
	"boss_hit": "res://assets/audio/boss_hit.wav",
	"dive": "res://assets/audio/dive.wav",
	"death": "res://assets/audio/death.wav",
	"victory": "res://assets/audio/victory.wav",
	"hull_hit": "res://assets/audio/hull_hit.wav",
	"hull_scrape": "res://assets/audio/hull_scrape.wav",
	"creak": "res://assets/audio/creak.wav",
	"sonar_echo": "res://assets/audio/sonar_echo.wav",
}

var _sfx_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _music_track := ""
var _music_tween: Tween
var _amb_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Master"
	_ambience.volume_db = -80.0
	add_child(_ambience)
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()


func _exit_tree() -> void:
	for p in _players:
		if p.playing:
			p.stop()
		p.stream = null
	if _music:
		_music.stop()
		_music.stream = null
	if _ambience:
		_ambience.stop()
		_ambience.stream = null
	_sfx_cache.clear()


func _apply_volumes() -> void:
	var master: float = GameState.settings.get("master", 0.85)
	var music: float = GameState.settings.get("music", 0.65)
	var sfx: float = GameState.settings.get("sfx", 0.85)
	var sfx_db := linear_to_db(maxf(0.0001, master * sfx))
	for p in _players:
		p.volume_db = sfx_db
	if _music.playing:
		_music.volume_db = linear_to_db(maxf(0.0001, master * music))
	if _ambience.playing:
		_ambience.volume_db = linear_to_db(maxf(0.0001, master * music * 0.55))


func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0, pitch_variance := 0.05) -> void:
	if not SFX.has(sfx_name):
		return
	var stream := _stream(SFX[sfx_name])
	if stream == null:
		return
	var player: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _players[0]
	player.stream = stream
	player.pitch_scale = maxf(0.05, pitch + _rng.randf_range(-pitch_variance, pitch_variance))
	player.volume_db = linear_to_db(maxf(0.0001, float(GameState.settings.get("master", 0.85)) * float(GameState.settings.get("sfx", 0.85)))) + volume_db
	player.play()


func play_music(track: String, fade := 1.0) -> void:
	if track == _music_track and _music.playing:
		return
	var path: String = MUSIC.get(track, "")
	if path == "":
		stop_music(fade)
		return
	var stream := _stream(path)
	if stream == null:
		return
	_music_track = track
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	var target_db := linear_to_db(maxf(0.0001, float(GameState.settings.get("master", 0.85)) * float(GameState.settings.get("music", 0.65))))
	if _music.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", -50.0, fade * 0.5)
		await _music_tween.finished
	_music.stream = stream
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music.volume_db = -50.0
	_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", target_db, fade)
	await _music_tween.finished


func stop_music(fade := 1.0) -> void:
	_music_track = ""
	if not _music.playing:
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -50.0, fade)
	await _music_tween.finished
	_music.stop()


func play_ambience(fade := 2.0) -> void:
	var stream := _stream("res://assets/audio/underwater_loop.ogg")
	if stream == null:
		return
	if _ambience.playing:
		return
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_ambience.stream = stream
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_ambience.volume_db = -50.0
	_ambience.play()
	var target := linear_to_db(maxf(0.0001, float(GameState.settings.get("master", 0.85)) * float(GameState.settings.get("music", 0.65)) * 0.35))
	_amb_tween = create_tween()
	_amb_tween.tween_property(_ambience, "volume_db", target, fade)


func stop_ambience(fade := 1.0) -> void:
	if not _ambience.playing:
		return
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_ambience, "volume_db", -50.0, fade)
	await _amb_tween.finished
	_ambience.stop()


func _stream(path: String) -> AudioStream:
	if _sfx_cache.has(path):
		return _sfx_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	_sfx_cache[path] = stream
	return stream
