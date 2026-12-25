## Apsara's presence on screen: her portrait in a ring of light that moves as she listens and speaks.
class_name Orb
extends Control

const GOLD := Color(0.89, 0.72, 0.36)
const BARS: int = 48
const PORTRAIT: Texture2D = preload("res://portrait.svg")

## 0 to 1: how lively the ring is.
var energy: float = 0.0
var _shown: float = 0.0
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	_shown = lerpf(_shown, clampf(energy, 0.0, 1.0), minf(1.0, delta * 12.0))
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.34
	draw_texture_rect(
		PORTRAIT, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false
	)
	draw_arc(centre, radius, 0.0, TAU, 96, GOLD, 2.5, true)
	for i: int in BARS:
		var angle: float = TAU * i / BARS
		var wave: float = 0.5 + 0.5 * sin(_time * 5.0 + i * 0.9) * sin(_time * 3.1 + i * 0.37)
		var reach: float = 4.0 + radius * 0.4 * wave * _shown
		var direction := Vector2.from_angle(angle)
		draw_line(
			centre + direction * (radius + 8.0),
			centre + direction * (radius + 8.0 + reach),
			Color(GOLD, 0.45 + 0.5 * _shown),
			2.5,
			true
		)
