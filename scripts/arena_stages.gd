extends RefCounted
# The halls of Hell as data, read by arena_builder.gd: size, waves and look of each hall
# (STAGES), the air drifting in it (MOTES) and how much dressing it gets (DRESS).

# One entry per hall. w / l are fractions of `size`. last_wave = clearing it opens the way on
# (-1 = the last hall, endless). The rest is the look: decay climbs from hall to hall.
const STAGES: Array = [
	{
		"name": "THE CELLAR", "sub": "Home. It was never empty.", "kind": "cellar", "w": 0.26, "l": 0.40, "last_wave": 3, "cover": 3, "ceiling": 4.4,
		"flesh": 0.9, "blood": 0.5, "top": 4.4, "patch": 0.5, "crack": 0.0, "hell": 0.0, "ritual": 0.0,
		"ambient": Color(0.5, 0.4, 0.36), "ambient_e": 1.9, "fog": Color(0.05, 0.025, 0.02), "fog_d": 0.008, "sun_e": 0.0,
		"light": Color(1.0, 0.58, 0.32), "light_e": 6.5, "lights": 14, "light_y": 2.9, "light_range": 19.0,
		"rails": false, "growths": 10, "gibs": 6, "fixture": "torch", "slab": 1.4, "pitch": 10.0,
	},
	{
		"name": "THE HALL OF HOOKS", "sub": "They hung their offerings here.", "kind": "hall", "w": 0.28, "l": 0.46, "last_wave": 6, "cover": 2, "ceiling": 5.2,
		"flesh": 0.9, "blood": 0.7, "top": 5.2, "patch": 0.45, "crack": 0.35, "hell": 0.35, "ritual": 0.0,
		"ambient": Color(0.48, 0.36, 0.32), "ambient_e": 1.9, "fog": Color(0.05, 0.025, 0.02), "fog_d": 0.009, "sun_e": 0.0,
		"light": Color(1.0, 0.5, 0.28), "light_e": 6.8, "lights": 10, "light_y": 3.0, "light_range": 19.0,
		"rails": true, "growths": 8, "gibs": 8, "fixture": "sconce", "slab": 2.2, "pitch": 10.0,
	},
	{
		"name": "THE ABATTOIR", "sub": "Salvation through suffering.", "kind": "abattoir", "w": 0.36, "l": 0.48, "last_wave": 9, "cover": 7, "ceiling": 6.5,
		"flesh": 1.0, "blood": 1.0, "top": 6.5, "patch": 0.38, "crack": 1.2, "hell": 0.65, "ritual": 0.0,
		"ambient": Color(0.46, 0.34, 0.31), "ambient_e": 3.0, "fog": Color(0.07, 0.02, 0.016), "fog_d": 0.01, "sun_e": 0.0,
		"light": Color(1.0, 0.36, 0.2), "light_e": 6.5, "lights": 10, "light_y": 4.2, "light_range": 20.0,
		"rails": true, "growths": 14, "gibs": 14, "fixture": "lamp", "slab": 2.4, "pitch": 12.0,
	},
	{
		"name": "THE BREACH", "sub": "It was watching the whole time.", "kind": "breach", "w": 0.42, "l": 0.5, "last_wave": -1, "cover": 6, "ceiling": 0.0,
		"flesh": 1.0, "blood": 1.0, "top": 9.0, "patch": 0.35, "crack": 2.4, "hell": 1.0, "ritual": 1.0,
		"ambient": Color(0.3, 0.05, 0.06), "ambient_e": 0.55, "fog": Color(0.2, 0.022, 0.022), "fog_d": 0.0065, "sun_e": 0.7, "sun_color": Color(1.0, 0.42, 0.32), "gate_depth": 16.0,
		"light": Color(0.9, 0.06, 0.04), "light_e": 2.2, "lights": 10, "light_y": 1.6, "light_range": 26.0,
		"rails": true, "growths": 16, "gibs": 20, "fixture": "vent", "slab": 0.0, "pitch": 12.0,
	},
]

# What drifts through the air of each hall (same order as STAGES).
# drift = constant push, speed = random wander (m/s), size in metres, life in seconds.
const MOTES: Array = [
	{"color": Color(0.75, 0.78, 0.85, 0.5), "amount": 160, "size": 0.05, "drift": Vector3(0.05, -0.06, 0.03), "speed": 0.25, "life": 10.0},   # nave: pale dust
	{"color": Color(0.7, 0.6, 0.6, 0.5), "amount": 140, "size": 0.05, "drift": Vector3(0.0, -0.04, 0.0), "speed": 0.2, "life": 10.0},       # hooks: warm dust
	{"color": Color(0.5, 0.48, 0.46, 0.7), "amount": 260, "size": 0.08, "drift": Vector3(0.12, -0.5, 0.05), "speed": 0.3, "life": 8.0},       # abattoir: falling ash
	{"color": Color(0.9, 0.08, 0.04, 0.9), "amount": 260, "size": 0.06, "drift": Vector3(0.25, 0.9, 0.1), "speed": 0.5, "life": 6.0},          # breach: rising embers
]

# How much industrial and gory dressing each hall gets (same order as STAGES, see _build_dressing).
const DRESS: Array = [
	{"pipes": false, "beams": false, "drums": 0, "grates": 3, "pools": 6, "streaks": 8, "bodies": 4, "skulls": 3, "spikes": 0},
	{"pipes": true, "beams": true, "drums": 3, "grates": 3, "pools": 10, "streaks": 16, "bodies": 6, "skulls": 4, "spikes": 1},
	{"pipes": true, "beams": true, "drums": 4, "grates": 4, "pools": 14, "streaks": 22, "bodies": 8, "skulls": 5, "spikes": 4},
	{"pipes": false, "beams": true, "drums": 2, "grates": 3, "pools": 14, "streaks": 28, "bodies": 10, "skulls": 8, "spikes": 8},
]
