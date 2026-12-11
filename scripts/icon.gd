class_name Icon
extends Control
## Small vector icons drawn in code (the UI fonts have no symbol glyphs): menu, chat, dots.

var kind := "menu"
var color := Color(0.97, 0.94, 0.87)
var filled := 0          # for "dots": how many of `count` are lit
var count := 4


static func make(k: String, size := 28.0, col := Color(0.97, 0.94, 0.87)) -> Icon:
	var i := Icon.new()
	i.kind = k
	i.color = col
	i.custom_minimum_size = Vector2(size, size)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	var s := size
	var w := maxf(2.0, s.y * 0.1)
	match kind:
		"menu":
			for k in 3:
				var y := s.y * (0.28 + 0.22 * k)
				draw_line(Vector2(s.x * 0.18, y), Vector2(s.x * 0.82, y), color, w, true)
		"chat":
			var r := Rect2(s.x * 0.12, s.y * 0.18, s.x * 0.76, s.y * 0.5)
			draw_rect(r, color, false, w)
			draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.3, s.y * 0.66), Vector2(s.x * 0.48, s.y * 0.66),
				Vector2(s.x * 0.28, s.y * 0.86)]), color)
			for k in 3:
				draw_circle(Vector2(s.x * (0.33 + 0.17 * k), s.y * 0.43), w * 0.7, color)
		"dots":
			var d := s.y * 0.5
			for k in count:
				var c := Vector2(d * 0.5 + k * d * 1.35, s.y * 0.5)
				if k < filled:
					draw_circle(c, d * 0.42, color)
				else:
					draw_arc(c, d * 0.38, 0, TAU, 20, Color(color.r, color.g, color.b, 0.6), 1.5, true)
