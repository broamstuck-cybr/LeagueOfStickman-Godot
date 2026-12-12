extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _current_bgm_path: String = ""
var muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -6.0
	add_child(_bgm_player)
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -2.0
		add_child(p)
		_sfx_players.append(p)


func set_muted(value: bool) -> void:
	muted = value
	if _bgm_player != null:
		_bgm_player.volume_db = -80.0 if muted else -6.0
		if muted:
			_bgm_player.stop()
		elif not _current_bgm_path.is_empty():
			var path_to_resume: String = _current_bgm_path
			_current_bgm_path = ""
			play_bgm(path_to_resume)
	for p in _sfx_players:
		p.volume_db = -80.0 if muted else -2.0
		if muted:
			p.stop()


func play_bgm(res_path: String) -> void:
	if res_path.is_empty():
		return
	if _current_bgm_path == res_path and (_bgm_player.playing or muted):
		return
	_current_bgm_path = res_path
	if muted:
		return
	var stream: AudioStream = GameData.get_audio_stream(res_path)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_bgm_player.stream = stream
	_bgm_player.volume_db = -6.0
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm_path = ""
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null


func stop_all() -> void:
	stop_bgm()
	for p in _sfx_players:
		if p != null:
			p.stop()
			p.stream = null


func play_sfx(res_path: String) -> void:
	if muted or res_path.is_empty() or _sfx_players.is_empty():
		return
	var stream: AudioStream = GameData.get_audio_stream(res_path)
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = stream
	player.play()


func play_role_sfx(role_id: String, cue: String) -> void:
	if muted or cue.is_empty():
		return
	var path: String = GameData.get_role_sfx_path(role_id, cue)
	if not path.is_empty():
		play_sfx(path)
