extends Node

# Style meter: rewards fast, aggressive, varied play with a rank (D -> SS),
# a score, and health back from kills ("blood heal"). Created by the WaveSpawner.

signal rank_changed(rank_index: int, rank_name: String)
signal bonus(text: String)

const RANKS: Array = ["D", "C", "B", "A", "S", "SS"]
const RANK_STEP: float = 100.0 / 6.0

# --- BLOOD HEAL ---
@export var heal_on_kill: float = 3.0
@export var heal_close_bonus: float = 3.0     # extra for kills within close_range
@export var close_range: float = 6.0
@export var heal_melee_bonus: float = 8.0
@export var heal_per_rank: float = 1.0
@export var heal_parry: float = 5.0

# --- METER ---
@export var chain_window: float = 1.4         # seconds between kills to keep a chain going
@export var decay_grace: float = 1.2          # seconds after a gain before the meter starts to drain
@export var base_decay: float = 3.0           # drain per second at rank D
@export var decay_per_rank: float = 3.0       # extra drain per rank
@export var hit_penalty: float = 18.0         # style lost when you take damage

var style: float = 0.0                        # 0..100
var rank: int = 0
var chain: int = 0

var _last_kill_time: float = -10.0
var _since_gain: float = 0.0
var _recent_weapons: Array = []
var _prev_health: float = -1.0
var _player = null


func _ready() -> void:
	GameManager.kill_event.connect(_on_kill)
	GameManager.parry_event.connect(_on_parry)
	_player = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	_since_gain += delta

	# Taking damage knocks the meter down.
	if _player:
		var hp = _player.get("current_health")
		if hp != null:
			var h: float = float(hp)
			if _prev_health >= 0.0 and h < _prev_health - 0.01:
				style = maxf(style - hit_penalty, 0.0)
				chain = 0
			_prev_health = h

	if _since_gain > decay_grace and style > 0.0:
		style = maxf(style - (base_decay + rank * decay_per_rank) * delta, 0.0)

	_update_rank()


func get_rank_name() -> String:
	return RANKS[rank]


func _update_rank() -> void:
	var new_rank: int = mini(int(style / RANK_STEP), RANKS.size() - 1)
	if new_rank != rank:
		var went_up: bool = new_rank > rank
		rank = new_rank
		rank_changed.emit(rank, RANKS[rank])
		if went_up:
			bonus.emit("RANK UP")
			if GameManager.juice:
				GameManager.juice.play("rank", -5.0, 0.85 + rank * 0.08, 0.0)


func _add_style(points: float) -> void:
	style = minf(style + points, 100.0)
	_since_gain = 0.0
	_update_rank()
	GameManager.score += int(points * 10.0 * (1.0 + rank * 0.5))


func _on_kill(info: Dictionary) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var points: float = 8.0
	var tags: Array = []

	if info.get("air", false):
		points += 5.0
		tags.append("AIRBORNE")
	if info.get("melee", false):
		points += 8.0
		tags.append("PUNCH")
	if info.get("slide", false):
		points += 4.0
		tags.append("SLIDE")
	if info.get("dash", false):
		points += 4.0
		tags.append("DASH")
	if info.get("slam", false):
		points += 6.0
		tags.append("SLAM")
	if info.get("head", false):
		points += 6.0
		tags.append("HEADSHOT")
	if info.get("unseen", false):
		points += 9.0
		tags.append("UNSEEN")
	var dist: float = float(info.get("distance", 99.0))
	if dist <= close_range:
		points += 3.0
		tags.append("POINT BLANK")

	# Kill chain
	if now - _last_kill_time <= chain_window:
		chain += 1
	else:
		chain = 1
	_last_kill_time = now
	if chain >= 3:
		points += minf(float(chain), 8.0)
		tags.append("%dX CHAIN" % chain)

	# Weapon variety
	var w: int = int(info.get("weapon", -1))
	if w >= 0:
		if not (w in _recent_weapons):
			points += 5.0
			tags.append("VARIETY")
		_recent_weapons.append(w)
		if _recent_weapons.size() > 3:
			_recent_weapons.pop_front()

	_add_style(points)
	for t in tags:
		bonus.emit(t)

	# Blood heal: fighting aggressively keeps you alive.
	var heal_amount: float = heal_on_kill + rank * heal_per_rank
	if dist <= close_range:
		heal_amount += heal_close_bonus
	if info.get("melee", false):
		heal_amount += heal_melee_bonus
	_heal_player(heal_amount)


func _on_parry() -> void:
	_add_style(14.0)
	bonus.emit("PARRY")
	_heal_player(heal_parry)


func _heal_player(amount: float) -> void:
	if _player and amount > 0.0 and _player.has_method("heal"):
		_player.heal(amount)
