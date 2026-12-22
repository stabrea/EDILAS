extends SceneTree

## Offline authoring tool. No runtime synthesis, file writes or sample imports.
## Output is one embedded bank of mono and stereo 16-bit PCM instruments.
const TARGET := "res://audio/bank.res"
const RATE := 24000
const D4 := 293.6647679174
const DURATION := {
	"wire": 1.8, "glass": 2.6, "reed": 1.24, "bow": 2.7, "choir": 3.4,
	"bass": 1.2, "skin": .74, "rim": .23, "sand": .22, "iron": 1.1,
	"wind": 5.5, "rain": 4.2, "hearth": 4.8, "surf": 5.2, "hollow": 4.8,
	"bird": 1.12, "owl": 1.65, "drop": .52, "sizzle": .72, "wood": .27,
	"step": .19, "swish": .28, "smash": .35, "grit": .58, "twang": .29,
	"ring": .97, "heart": .7, "knell": 1.9, "swell": 1.4, "chink": .17,
}
const BEDS := ["wind", "rain", "hearth", "surf", "hollow"]
const SPATIAL := ["wire", "glass", "reed", "bow", "choir", "iron", "bird", "owl", "knell", "swell"]

func _initialize() -> void:
	if FileAccess.file_exists(TARGET) and not OS.get_cmdline_user_args().has("--replace-edilas-bank"):
		printerr("Refusing to replace ", TARGET, ". Explicit rebuild flag is -- --replace-edilas-bank")
		quit(1)
		return
	var bank := Resource.new()
	for sound: String in DURATION:
		var looped: bool = BEDS.has(sound)
		var stereo: bool = looped or SPATIAL.has(sound)
		var wave := AudioStreamWAV.new()
		wave.resource_name = sound
		wave.stereo = stereo
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = RATE
		var mono: PackedFloat32Array = _synthesize(sound, 0, looped)
		var right: PackedFloat32Array = _synthesize(sound, 1, true) if looped else mono
		var peak := 0.0001
		for sample: float in mono:
			peak = maxf(peak, absf(sample))
		for sample: float in right:
			peak = maxf(peak, absf(sample))
		var bytes := PackedByteArray()
		var stride := 4 if stereo else 2
		# Godot 4.8 reads loop-end before wrapping. Keep that frame valid.
		bytes.resize((mono.size() + int(looped)) * stride)
		var scale := 28200.0 / peak
		for i in mono.size():
			var a := mono[i]
			var b := right[i]
			# Different early reflections at the two ears, preserving the direct attack.
			if stereo and not looped:
				a = .78 * a + .15 * mono[maxi(i - 419, 0)] - .07 * mono[maxi(i - 1287, 0)]
				b = .78 * b - .08 * mono[maxi(i - 632, 0)] + .14 * mono[maxi(i - 1102, 0)]
			bytes.encode_s16(i * stride, roundi(a * scale))
			if stereo:
				bytes.encode_s16(i * stride + 2, roundi(b * scale))
		if looped:
			for channel_byte in stride:
				bytes[mono.size() * stride + channel_byte] = bytes[channel_byte]
		wave.data = bytes
		if looped:
			wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wave.loop_begin = 0
			wave.loop_end = mono.size()
		bank.set_meta(sound, wave)
	var result := ResourceSaver.save(bank, TARGET)
	print("EDILAS • ", DURATION.size(), " instruments and textures at ", RATE, " Hz. ", error_string(result))
	quit(result)

func _synthesize(sound: String, ear: int, looped: bool) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1927441 + sound.hash() + ear
	var n := roundi(float(DURATION[sound]) * RATE)
	var overlap := int(RATE * .32) if looped else 0
	var data := PackedFloat32Array()
	data.resize(n + overlap)
	var slow := 0.0
	var soft := 0.0
	var soft2 := 0.0
	var mid := 0.0
	var pop := 0.0
	var pop_rate := .0
	var phase := rng.randf() * TAU
	for i in data.size():
		var t := float(i) / RATE
		var f := TAU * D4 * t
		var noise := rng.randf_range(-1.0, 1.0)
		slow += .003 * (noise - slow)
		soft += .052 * (noise - soft)
		soft2 += .061 * (soft - soft2)
		mid += .43 * (noise - mid)
		var high := noise - mid
		var v := 0.0
		match sound:
			"wire": # plucked D4, bright bridge slowly recedes
				v = (.78 * sin(f) + .36 * sin(f*1.005)) * exp(-3.15*t)
				v += (.53 * sin(2.002*f) + .21 * sin(3.009*f)) * exp(-6.4*t)
				v += (.15*sin(5.044*f) + .20*mid) * exp(-42*t)
			"glass": # D5, inharmonic tuned glass
				v = (.62 * sin(f*2.0) + .23*sin(1.996*f)) * exp(-1.46*t)
				v += (.20 * sin(5.421*f) + .12*sin(8.16*f) + .11*sin(3.0*f)) * exp(-5.2*t)
			"reed": # D5
				var voice := f*2.0 + .33 * sin(32*t) - .19 * exp(-27*t)
				v = (.68*sin(voice) + .17*sin(voice*2) + .06*sin(voice*3) + .17*soft)
				v *= (1.0 - exp(-28*t)) * exp(-1.3*t) * (1.0 + .10*sin(t*21))
			"bow": # D3
				var body := f*.5 + .11*sin(27*t)
				v = sin(body) + .46*sin(2.004*body) + .17*sin(2.996*body)
				v += .14*sin(4.008*body) + .11*sin(5*body) + .13*soft
				v *= (1.0 - exp(-5*t)) * exp(-.81*t)
			"choir": # D4
				for detune: float in [.995, 1.001, 1.005]:
					var voice := f*detune + sin(26*t+detune*128)*.20
					v += sin(voice)*.76 + .25*sin(voice*2) + .09*sin(voice*3) + .06*sin(voice*5)
				v *= (1.0-exp(-2.3*t))*exp(-.62*t)
			"bass":
				v = (sin(.5*f) + .41*sin(f) + .19*sin(1.506*f))*exp(-3.2*t)
			"skin":
				v = sin(TAU*66*t - 4.8*exp(-54*t))*exp(-7*t) + (soft*2+mid*.42)*exp(-21*t)
			"rim":
				v = (sin(f*1.28) + .55*sin(f*2.62) + .68*mid)*exp(-38*t)
			"sand":
				v = high*exp(-27*t)
			"iron":
				v = (sin(4.15*f) + .56*sin(6.32*f) + .45*sin(9.15*f))*exp(-6*t) + .8*mid*exp(-72*t)
			"wind":
				v = (soft2 + slow*1.8) * (.72 + .22*sin(t*2.5+phase) + .12*sin(t*4.73))
			"rain", "hearth", "surf":
				if rng.randf() < (.004 if sound == "rain" else .0006):
					pop = rng.randf_range(.3,1.25)
					pop_rate = rng.randf_range(1320, 3400)
				pop *= .991
				if sound == "hearth":
					v = (2.3*soft2 + 4.1*slow) + (high + .5*mid)*pop*1.1
				elif sound == "rain":
					v = (.31*mid + .40*soft + .21*high + .24*pop*sin(TAU*pop_rate*t))
				else:
					v = (1.35*slow + soft2 + .17*mid) * (.67 + .34*sin(t*2.25+phase))
			"hollow":
				v = 2.1*slow + .4*soft2 + .1*sin(.25*f+phase+.9*sin(3*t))
			"bird":
				for offset: float in [.0, .145, .61, .785]:
					var local := t - offset
					if local >= 0 and local < .132:
						v += sin(TAU*(1870.0-410*offset+3720*local)*local) * pow(sin(PI*local/.132), 2)
			"owl":
				v = sin(324*TAU*t+6.1*sin(t*8)) * (exp(-87*pow(t-.16,2))+.72*exp(-14*pow(t-.96,2)))
			"drop":
				v = sin(TAU*789*t + 32.0*exp(-61*t))*exp(-14*t)
			"sizzle":
				v = (high + mid) * sin(PI*t/.72) * (.5 + soft)
			"wood":
				v = (.47*sin(1.13*f) + .68*sin(.70*f) + mid + .62*high) * exp(-29*t)
			"step":
				v = (2.4*soft2 + 1.1*soft + mid*.19 + .26*sin(116*TAU*t)) * exp(-24*t)
			"swish":
				v = (soft + .18*mid + .8*soft2) * pow(sin(PI*t/.28),2)
			"smash":
				v = (sin(84*TAU*t - 8*exp(-39*t)) + .83*mid + soft*2.1) * exp(-15*t)
			"grit":
				v = (soft2 + .44*soft + .11*mid) * (1+sin(113*t)) * exp(-5*t)
			"twang":
				v = (sin(f*1.46-8*exp(-72*t)) + .49*sin(2*f) + .36*high)*exp(-19*t)
			"ring":
				v = (sin(f*2)*.7+sin(2.993*f)*.45 + sin(3.997*f)*.28) * exp(-5.3*t)
			"heart":
				v = sin(74*TAU*t) * (exp(-510*pow(t-.085,2))+.65*exp(-280*pow(t-.255,2)))
			"knell":
				v = (sin(f*.5) + .47*sin(f*.516) + .2*sin(1.5*f)+.24*sin(1.25*f))*exp(-2*t)
			"swell":
				v = (sin(f) + .73*sin(2.013*f) + .36*sin(3.003*f) + .78*soft2)*pow(sin(PI*t/1.4),3)
			"chink":
				v = (.54*sin(4.14*f) + .46*sin(6.96*f) + .30*mid)*exp(-29*t)
		if not looped:
			var attack := .002 if sound in ["wood","step","rim","smash","iron","chink"] else .008
			v *= smoothstep(0.0,attack,t) * smoothstep(0.0,minf(.25, float(DURATION[sound])*.3),float(n-i)/RATE)
		data[i] = v
	# Overlap the release onto the first samples. Last n-1 therefore joins n.
	for i in overlap:
		var u := .5 * PI * float(i) / overlap
		data[i] = data[n+i]*cos(u) + data[i]*sin(u)
	data.resize(n)
	return data
