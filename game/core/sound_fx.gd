class_name SoundFX
extends Node

## 《玄墟》 Zero-Dependency Procedural Fantasy PCM Audio Engine (AudioStreamWAV)
## Synthesizes rich multi-layered acoustics at startup:
## - 3-Hit Wind-Blade Combo
## - All 5 Companion Bond Arts (Gale Charge, Cloud-Fox Wind Dive, Ember Thunder, Spirit Vine Chimes, Harmony Bell)
## - Wind-Step Time Dilation, Resonance Ascension Bell, & Sparkling Loot Pickup Chimes!

const SAMPLE_RATE := 22050
# 真实采样库（Kenney CC0，assets/audio/sfx/）：多 variants 随机播放避免重复感；加载失败自动回退合成
const SAMPLE_DIR := "res://assets/audio/sfx/"
const SAMPLE_MAP := {
	"step_grass": ["footstep_grass_000", "footstep_grass_001", "footstep_grass_002", "footstep_grass_003", "footstep_grass_004"],
	"step_stone": ["footstep_concrete_000", "footstep_concrete_001", "footstep_concrete_002", "footstep_concrete_003", "footstep_concrete_004"],
	"slash_0": ["knifeSlice"],
	"slash_1": ["knifeSlice2"],
	"slash_2": ["chop", "impactMetal_medium_000", "impactMetal_medium_001"],
	"hit": ["impactPunch_medium_000", "impactPunch_medium_001", "impactPunch_medium_002"],
	"crit": ["impactPunch_heavy_000", "impactPunch_heavy_001", "impactPunch_heavy_002"],
	"breakthrough": ["impactBell_heavy_000"],
	"cauldron_gong": ["impactBell_heavy_001"],
	"loot_common": ["handleCoins"],
	"loot_rare": ["handleCoins2"],
}
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _amb_wind: AudioStreamPlayer = null
var _amb_rain: AudioStreamPlayer = null
var _amb_ocean: AudioStreamPlayer = null
var _bgm_player: AudioStreamPlayer = null
var _pool_idx: int = 0
var enabled: bool = true
var _weather_mode: String = "sunny"

func _ready() -> void:
	for i in range(12):
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -6.0
		add_child(ap)
		_players.append(ap)

	# 真实采样优先（Kenney CC0）：先加载真实采样，仅在缺失时才惰性合成回退，显著缩短启动时间！
	var real_keys := 0
	for key in SAMPLE_MAP:
		var variants: Array[AudioStream] = []
		for base_name in SAMPLE_MAP[key]:
			var s = load(SAMPLE_DIR + str(base_name) + ".ogg")
			if s is AudioStream:
				variants.append(s as AudioStream)
		if not variants.is_empty():
			_streams[key] = variants
			real_keys += 1
	print("[SoundFX] Real samples: %d/%d keys loaded (Kenney CC0); synth fallback only for missing keys" % [real_keys, SAMPLE_MAP.size()])

	# Only synthesize fallback SFX if Kenney OGG failed to load
	if not _streams.has("step_stone"): _streams["step_stone"] = _gen_footstep(0.085, 620.0, 240.0, 0.28)
	if not _streams.has("step_grass"): _streams["step_grass"] = _gen_footstep(0.11, 1400.0, 480.0, 0.18)
	_streams["step_water"] = _gen_water_step(0.18)
	if not _streams.has("slash_0"): _streams["slash_0"] = _gen_sword_slash(0.20, 1480.0, 380.0, 1860.0, 0.36, false)
	if not _streams.has("slash_1"): _streams["slash_1"] = _gen_sword_slash(0.24, 620.0, 1780.0, 2240.0, 0.42, false)
	if not _streams.has("slash_2"): _streams["slash_2"] = _gen_sword_slash(0.38, 1280.0, 160.0, 980.0, 0.56, true)
	if not _streams.has("hit"): _streams["hit"] = _gen_impact(0.15, 190.0, 0.46, false)
	if not _streams.has("crit"): _streams["crit"] = _gen_impact(0.24, 250.0, 0.58, true)
	_streams["dodge"] = _gen_whoosh(0.18, 950.0, 1680.0, 0.32)
	_streams["perfect_dodge"] = _gen_witch_time(0.72)
	if not _streams.has("breakthrough"): _streams["breakthrough"] = _gen_ancient_bell_breakthrough(1.55)
	if not _streams.has("cauldron_gong"): _streams["cauldron_gong"] = _gen_ancient_bell_breakthrough(1.15)
	if not _streams.has("loot_common"): _streams["loot_common"] = _gen_chime([659.25, 880.0, 1318.5], 0.34)
	if not _streams.has("loot_rare"): _streams["loot_rare"] = _gen_chime([587.33, 783.99, 1046.5, 1567.98], 0.54)

	# Soft looping open-world ambient soundscape (gentle mountain valley breeze + dynamic spring rain!)
	_amb_wind = AudioStreamPlayer.new()
	_amb_wind.stream = _gen_ambient_loop(3.6, false)
	_amb_wind.volume_db = -23.0
	add_child(_amb_wind)
	_amb_wind.play()

	_amb_rain = AudioStreamPlayer.new()
	_amb_rain.stream = _gen_ambient_loop(3.2, true)
	_amb_rain.volume_db = -60.0
	add_child(_amb_rain)
	_amb_rain.play()

	# Rhythmic coastal sea-wave surf ambience (modulated dynamically by distance to coast!)
	_amb_ocean = AudioStreamPlayer.new()
	_amb_ocean.stream = _gen_ocean_surf_loop(6.4)
	_amb_ocean.volume_db = -24.0
	add_child(_amb_ocean)
	_amb_ocean.play()

	# Gentle Ghibli/Shinkai Fmaj7-G6-Em7-Am9 warm seaside piano & chime BGM loop
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.stream = _gen_seaside_bgm_loop()
	_bgm_player.volume_db = -18.5
	add_child(_bgm_player)
	_bgm_player.play()

func _exit_tree() -> void:
	for p in [_amb_wind, _amb_rain, _amb_ocean, _bgm_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null
	for ap in _players:
		if is_instance_valid(ap):
			ap.stop()
			ap.stream = null
	_streams.clear()

func _play(key: String, vol_db: float = -6.0, pitch_var: float = 0.06) -> void:
	if not enabled or not _streams.has(key) or _players.is_empty():
		return
	var ap := _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _players.size()
	var val = _streams[key]
	if val is Array:
		var arr: Array = val
		ap.stream = arr[randi() % arr.size()]
	else:
		ap.stream = val
	ap.volume_db = vol_db
	ap.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	ap.play()

func play_footstep(surface: String, sprinting: bool = false) -> void:
	var key := "step_water" if surface == "water" else ("step_stone" if surface == "stone" else "step_grass")
	_play(key, -11.0 if not sprinting else -7.5, 0.12)

func play_slash(combo_idx: int = 0) -> void:
	var idx := clampi(combo_idx, 0, 2)
	_play("slash_%d" % idx, -3.5 if idx == 2 else -5.2, 0.08)

func play_hit(is_crit: bool = false) -> void:
	_play("crit" if is_crit else "hit", -3.2 if is_crit else -5.8, 0.08)

func play_skill(skill_idx: int) -> void:
	var idx := clampi(skill_idx, 0, 4)
	var key := "skill_%d" % idx
	if not _streams.has(key):
		match idx:
			0: _streams[key] = _gen_bull_roar(0.62)
			1: _streams[key] = _gen_eagle_cry(0.52)
			2: _streams[key] = _gen_thunder(0.75)
			3: _streams[key] = _gen_chime([523.25, 587.33, 659.25, 783.99, 880.0, 1046.5], 0.92)
			_: _streams[key] = _gen_harmony_bell(0.95)
	_play(key, -3.0, 0.04)

func play_dodge(perfect: bool = false) -> void:
	_play("perfect_dodge" if perfect else "dodge", -2.5 if perfect else -7.0, 0.04)

func play_witch_time() -> void:
	_play("perfect_dodge", -2.0, 0.02)

func play_breakthrough() -> void:
	_play("breakthrough", -6.0, 0.01)

func play_cauldron_gong() -> void:
	_play("cauldron_gong", -6.5, 0.03)

func play_loot_pickup(is_rare: bool = false) -> void:
	_play("loot_rare" if is_rare else "loot_common", -3.8 if is_rare else -5.5, 0.05)

func set_ambient_weather(weather_mode: String) -> void:
	_weather_mode = weather_mode
	if _amb_wind == null or _amb_rain == null:
		return
	if not enabled:
		_amb_wind.volume_db = -80.0
		_amb_rain.volume_db = -80.0
		return
	var is_rain := (weather_mode == "rain")
	_amb_wind.volume_db = -20.0 if is_rain else -23.0
	_amb_rain.volume_db = -16.5 if is_rain else -80.0

func update_spatial_ambience(coast_proximity: float, is_flying: bool, is_night: bool, delta: float) -> void:
	if not enabled:
		return
	var k := minf(1.0, delta * 3.5)
	if _amb_ocean != null and is_instance_valid(_amb_ocean):
		var tgt_ocean := lerpf(-32.0, -15.5, clampf(coast_proximity, 0.0, 1.0))
		_amb_ocean.volume_db = lerpf(_amb_ocean.volume_db, tgt_ocean, k)
	if _amb_wind != null and is_instance_valid(_amb_wind):
		var tgt_wind := -13.5 if is_flying else -23.5
		_amb_wind.volume_db = lerpf(_amb_wind.volume_db, tgt_wind, k)
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.pitch_scale = lerpf(_bgm_player.pitch_scale, 0.92 if is_night else 1.0, k * 0.5)
		_bgm_player.volume_db = lerpf(_bgm_player.volume_db, -20.5 if is_night else -18.5, k * 0.5)

func toggle_mute() -> bool:
	enabled = not enabled
	for p in [_amb_wind, _amb_rain, _amb_ocean, _bgm_player]:
		if p != null and is_instance_valid(p):
			if not enabled:
				p.volume_db = -80.0
	if enabled:
		set_ambient_weather(_weather_mode)
		if _amb_ocean != null: _amb_ocean.volume_db = -24.0
		if _bgm_player != null: _bgm_player.volume_db = -18.5
	return enabled

static func _gen_ocean_surf_loop(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var wn := randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, wn, 0.045)
		lp2 = lerpf(lp2, lp1, 0.022)
		# Gentle rhythmic surf wash (2 wave swells per loop)
		var wave := pow(0.5 + 0.5 * sin(t * TAU * 2.0 - PI * 0.5), 1.65)
		var foam := lp1 * (0.28 + 0.52 * wave) + lp2 * 1.15
		var edge := minf(1.0, minf(t * 16.0, (1.0 - t) * 16.0))
		out[i] = clampf(foam * (0.42 + 0.58 * wave) * edge * 0.55, -0.85, 0.85)
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav

static func _gen_seaside_bgm_loop() -> AudioStreamWAV:
	# 12.8s seamless 4-bar seaside storybook progression: Fmaj7 -> G6 -> Em7 -> Am9 (felt piano + airy chime)
	var dur := 12.8
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var chords := [
		[174.61, 220.00, 261.63, 329.63, 523.25, 659.25], # Fmaj7
		[196.00, 246.94, 293.66, 329.63, 587.33, 659.25], # G6
		[164.81, 196.00, 246.94, 293.66, 493.88, 587.33], # Em7
		[220.00, 261.63, 329.63, 392.00, 493.88, 659.25], # Am9
	]
	var bar_dur := dur / 4.0
	for b in range(4):
		var notes: Array = chords[b]
		var bar_t0 := float(b) * bar_dur
		# Warm sustained pad + arpeggiated felt-piano notes
		for ni in range(notes.size()):
			var f: float = float(notes[ni])
			var onset := bar_t0 + float(ni) * 0.42
			var ndur := minf(3.2, dur - onset)
			var i0 := int(onset * SAMPLE_RATE)
			var i1 := mini(n, int((onset + ndur) * SAMPLE_RATE))
			var amp := 0.13 if ni < 4 else 0.065
			for i in range(i0, i1):
				var lt := float(i - i0) / float(SAMPLE_RATE)
				var env := minf(1.0, lt / 0.035) * exp(-lt * (0.95 if ni < 4 else 1.65))
				var s := sin(TAU * f * lt) * 0.78 + sin(TAU * f * 2.0 * lt) * 0.18 * exp(-lt * 2.4) + sin(TAU * f * 3.0 * lt) * 0.04 * exp(-lt * 4.0)
				out[i] += s * env * amp
	# Gentle seamless crossfade at loop edges
	for i in range(n):
		var t := float(i) / float(n)
		var edge := minf(1.0, minf(t * 28.0, (1.0 - t) * 28.0))
		out[i] = clampf(out[i] * edge * 0.72, -0.82, 0.82)
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav

static func _gen_ambient_loop(dur: float, is_rain: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	var alpha1 := 0.16 if is_rain else 0.035
	var alpha2 := 0.08 if is_rain else 0.015
	for i in range(n):
		var t := float(i) / float(n)
		var wn := randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, wn, alpha1)
		lp2 = lerpf(lp2, lp1, alpha2)
		var swell := 0.78 + 0.22 * sin(t * TAU)
		var edge := minf(1.0, minf(t * 14.0, (1.0 - t) * 14.0))
		var sample := (lp1 * 0.55 + lp2 * 0.45) if is_rain else lp2 * 1.45
		out[i] = clampf(sample * swell * edge * 0.48, -0.85, 0.85)
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav

static func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

static func _gen_footstep(dur: float, f_start: float, f_end: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 14.0) * sin(minf(1.0, t * 25.0) * PI * 0.5)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var noise := randf_range(-1.0, 1.0)
		prev = lerpf(prev, noise, 0.35)
		out[i] = (sin(phase) * 0.32 + prev * 0.68) * env * amp
	return _pack_pcm(out)

static func _gen_water_step(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(t * PI) * exp(-t * 4.0)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18 + t * 0.25)
		var bubble := sin(float(i) * 0.18 + sin(float(i) * 0.015) * 4.0) * 0.25
		out[i] = (lp * 0.75 + bubble) * env * 0.34
	return _pack_pcm(out)

static func _gen_whoosh(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(pow(t, 0.6) * PI)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), clampf(freq / 2400.0, 0.08, 0.75))
		out[i] = (sin(phase) * 0.42 + lp * 0.58) * env * amp
	return _pack_pcm(out)

## Metallic Sword-Qi Slash (layered blade air-slice + crisp steel harmonic ring + optional earth-cleave sub-boom!)
static func _gen_sword_slash(dur: float, f0: float, f1: float, ring_hz: float, amp: float, heavy_slam: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph_whoosh := 0.0
	var ph_sub := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(pow(t, 0.52) * PI)
		var freq := lerpf(f0, f1, t)
		ph_whoosh += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), clampf(freq / 2600.0, 0.10, 0.80))
		var steel := (sin(float(i) * TAU * ring_hz / float(SAMPLE_RATE)) + 0.5 * sin(float(i) * TAU * (ring_hz * 1.47) / float(SAMPLE_RATE))) * exp(-t * 9.5) * 0.28
		var s := (sin(ph_whoosh) * 0.34 + lp * 0.56) * env + steel
		if heavy_slam and t > 0.24:
			var ts := (t - 0.24) / 0.76
			ph_sub += TAU * lerpf(135.0, 40.0, ts) / float(SAMPLE_RATE)
			s += (sin(ph_sub) * 0.75 + lp * 0.45) * exp(-ts * 5.8) * 0.85
		out[i] = clampf(s * amp, -0.95, 0.95)
	return _pack_pcm(out)

## [1] 风岚冲撞: Deep Guardian Beast Roar (FM low-frequency growl + resonant stomp shockwave)
static func _gen_bull_roar(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var mod_ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 7.0) * PI * 0.5) * exp(-t * 2.6)
		var base_f := lerpf(98.0, 52.0, t)
		mod_ph += TAU * (base_f * 0.52) / float(SAMPLE_RATE)
		ph += TAU * (base_f + sin(mod_ph) * 26.0) / float(SAMPLE_RATE)
		var growl := tanh(sin(ph) * 2.4 + sin(ph * 2.0) * 0.75) * 0.58
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		var stomp := sin(float(i) * TAU * lerpf(110.0, 38.0, minf(1.0, t * 3.5)) / float(SAMPLE_RATE)) * exp(-t * 7.0) * 0.65
		out[i] = clampf((growl + lp * 0.38 + stomp) * env * 0.72, -0.95, 0.95)
	return _pack_pcm(out)

## [2] 青鳞鹰俯冲: High-Frequency Piercing Eagle Cry + Razor Wind Slice!
static func _gen_eagle_cry(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 12.0) * PI * 0.5) * exp(-t * 3.8)
		var vibrato := sin(t * TAU * 22.0) * 95.0
		var freq := lerpf(2680.0, 1380.0, pow(t, 0.75)) + vibrato
		ph += TAU * freq / float(SAMPLE_RATE)
		var cry := (sin(ph) * 0.55 + sin(ph * 2.0) * 0.22) * env
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.42)
		var wind := lp * sin(t * PI) * 0.45
		out[i] = clampf((cry * 0.58 + wind * 0.52) * 0.65, -0.95, 0.95)
	return _pack_pcm(out)

## [5] 万灵共鸣: Deep Resonance Sub-Bass + Soaring Crystal Wind Bell!
static func _gen_harmony_bell(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph_sub := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 9.0) * PI * 0.5) * exp(-t * 2.1)
		ph_sub += TAU * lerpf(74.0, 44.0, t) / float(SAMPLE_RATE)
		var sub := (sin(ph_sub) * 0.65 + sin(ph_sub * 2.0) * 0.25) * (0.78 + 0.22 * sin(t * TAU * 6.0))
		var bell := (sin(float(i) * TAU * 587.33 / float(SAMPLE_RATE)) * 0.24 + sin(float(i) * TAU * 880.0 / float(SAMPLE_RATE)) * 0.16) * exp(-t * 3.4)
		out[i] = clampf((sub + bell) * env * 0.68, -0.95, 0.95)
	return _pack_pcm(out)

## Wind-Step Time Dilation Warp (crystalline time-slow pitch drop + ethereal chime!)
static func _gen_witch_time(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(minf(1.0, t * 18.0) * PI * 0.5) * exp(-t * 3.0)
		var warp_f := lerpf(980.0, 145.0, pow(t, 0.55))
		ph += TAU * warp_f / float(SAMPLE_RATE)
		var warp := sin(ph) * 0.45
		var ping := (sin(float(i) * TAU * 1318.5 / float(SAMPLE_RATE)) + 0.6 * sin(float(i) * TAU * 1760.0 / float(SAMPLE_RATE))) * exp(-t * 6.5) * 0.35
		out[i] = clampf((warp + ping) * env * 0.68, -0.95, 0.95)
	return _pack_pcm(out)

## Ancient Temple Bronze Bell + Ascending Pentatonic Celestial Chimes for Realm Breakthrough!
static func _gen_ancient_bell_breakthrough(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var partials := [110.0, 220.0, 329.63, 440.0, 587.33]
	var weights := [0.46, 0.30, 0.18, 0.12, 0.10]
	var arp := [523.25, 659.25, 783.99, 1046.5, 1318.5]
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		# Deep ancient bronze temple bell strike at t=0
		var bell_env := sin(minf(1.0, t * 45.0) * PI * 0.5) * exp(-sec * 2.1)
		for p_i in range(partials.size()):
			var f: float = partials[p_i]
			s += sin(sec * TAU * f) * float(weights[p_i]) * exp(-sec * (1.2 + float(p_i) * 0.55))
		s *= bell_env
		# Ascending Xianxia pentatonic shimmer
		for a_i in range(arp.size()):
			var dt := sec - float(a_i) * 0.095
			if dt > 0.0:
				s += sin(dt * TAU * float(arp[a_i])) * exp(-dt * 4.8) * 0.16
		out[i] = clampf(s * 0.78, -0.95, 0.95)
	return _pack_pcm(out)

static func _gen_impact(dur: float, f0: float, amp: float, is_crit: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := exp(-t * 11.0)
		phase += TAU * lerpf(f0, 48.0, t) / float(SAMPLE_RATE)
		var body := sin(phase) * 0.65 + randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.45
		if is_crit:
			body += sin(float(i) * TAU * 1320.0 / float(SAMPLE_RATE)) * exp(-t * 8.0) * 0.35
		out[i] = clampf(body * env * amp, -0.95, 0.95)
	return _pack_pcm(out)

static func _gen_thunder(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var crack := exp(-t * 24.0) * randf_range(-1.0, 1.0) * 0.85
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.085)
		var rumble := lp * exp(-t * 2.8) * (0.72 + 0.28 * sin(t * 48.0))
		out[i] = clampf((crack + rumble * 1.45) * 0.65, -0.95, 0.95)
	return _pack_pcm(out)

static func _gen_chime(freqs: Array, dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		for k in range(freqs.size()):
			var start_t := float(k) * 0.075
			if sec >= start_t:
				var dt := sec - start_t
				var f: float = float(freqs[k])
				var env := exp(-dt * 4.5) * minf(1.0, dt * 65.0)
				s += (sin(dt * TAU * f) * 0.65 + sin(dt * TAU * f * 2.0) * 0.22 + sin(dt * TAU * f * 3.0) * 0.10) * env
		out[i] = clampf(s * 0.30 * (1.0 - t * 0.20), -0.92, 0.92)
	return _pack_pcm(out)
