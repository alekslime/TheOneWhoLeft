extends Node
signal wave_started(wave: int, enemy_count: int)
signal wave_cleared(wave: int)
var arena_rect: Rect2
var full_clear_wave: int = 0
var hold_waves: bool = false
var hold_message: String = ""
var time_left: float = 0.0
