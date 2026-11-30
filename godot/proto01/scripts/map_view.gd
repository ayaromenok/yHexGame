extends Control
class_name MapView

signal console_message(msg: String)

# ---- camera ----
var offset := Vector2.ZERO
var zoom := 1.0
var _auto_fit_pending := true

# ---- map & avatars ----
var grid: Array = []
var header := ""
var avatars: Array = []  # {name, color, q, r}
var selected_index := 0

const HEX_SIZE := 40.0
const SQRT3 := 1.7320508075688772
const BG_COLOR := Color("#101418")
const AVATAR_RADIUS := 22.0

# directions: 8=N, 2=S, 7=NW, 9=NE, 1=SW, 3=SE, plus cursor keys & page-keys
const ARROW_DIRS := {
	KEY_KP_8: [0, -1], KEY_UP: [0, -1],
	KEY_KP_9: [1, -1], KEY_RIGHT: [1, -1],
	KEY_KP_3: [1, 0],  KEY_PAGEDOWN: [1, 0],
	KEY_KP_2: [0, 1],  KEY_DOWN: [0, 1],
	KEY_KP_1: [-1, 1], KEY_PAGEUP: [-1, 1],
	KEY_KP_7: [-1, 0], KEY_LEFT: [-1, 0],
}

const AVATAR_DEFAULTS := [
	{"name": "Avatar A", "color": Color("#4CD964"), "q": 4, "r": 9},
	{"name": "Avatar B", "color": Color("#FFCC33"), "q": 14, "r": 14},
]

func _ready() -> void:
	custom_minimum_size = Vector2(300, 300)
	_load_or_reset()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var e := event as InputEventKey
		if e.pressed and not e.echo:
			var esc_key := e.keycode
			if esc_key == KEY_TAB:
				toggle_selection()
				e.accept()
				return
			if ARROW_DIRS.has(esc_key):
				var d: Array = ARROW_DIRS[esc_key]
				move_selected(int(d[0]), int(d[1]))
				e.accept()
				return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_on_click(event.position)
		event.accept()


# ---------- loading & reset ----------
func _load_or_reset() -> void:
	var res := HexMap.load("res://map.txt")
	if res["ok"]:
		grid = res["rows"]
		header = String(res["header"])
		_emit("Map loaded from res://map.txt (20x20, header %s)." % header)
	else:
		_emit("Map load failed: %s" % res["error"])
		grid = HexMap.default_grid()
		_emit("Using built-in default map.")
		var err := HexMap.save("res://map.txt", grid)
		if err != "":
			_emit("Could not save default map: %s" % err)
		else:
			_emit("Default map saved to res://map.txt.")
		header = ""
	_reset_avatars()


func _reset_avatars() -> void:
	avatars = []
	for def in AVATAR_DEFAULTS:
		avatars.append({"name": def["name"], "color": def["color"], "q": def["q"], "r": def["r"]})
	selected_index = 0
	_emit("Selected %s at (%d, %d)." % [avatars[0]["name"], avatars[0]["q"], avatars[0]["r"]])


func reload_map() -> void:
	_reset_avatars()
	_load_or_reset()
	_emit("Map reloaded from res://map.txt.")


func save_map() -> void:
	var err := HexMap.save("res://map.txt", grid)
	if err == "":
		_emit("Map saved to res://map.txt.")
	else:
		_emit("Map save failed: %s" % err)


func reveal_help() -> void:
	_emit("Controls: Tab = select avatar | arrows/numpad/PageUp/PageDown move | click avatar to select | click adjacent tile to move.")


# ---------- coordinate math ----------
func hex_center(q: int, r: int) -> Vector2:
	return Vector2(HEX_SIZE * 1.5 * float(q), HEX_SIZE * SQRT3 * (float(r) + float(q) * 0.5))


func screen_to_world(p: Vector2) -> Vector2:
	return (p - offset) / zoom


func world_to_screen(p: Vector2) -> Vector2:
	return p * zoom + offset


func world_to_qr(p: Vector2) -> Vector2i:
	var qf := (2.0 / 3.0 * p.x) / HEX_SIZE
	var rf := (p.y / (SQRT3 * HEX_SIZE)) - qf * 0.5
	var sf := -qf - rf
	var rq: int = int(roundf(qf))
	var rr: int = int(roundf(rf))
	var rs: int = int(roundf(sf))
	var dq: float = abs(float(rq) - qf)
	var dr: float = abs(float(rr) - rf)
	var ds: float = abs(float(rs) - sf)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	else:
		rs = -rq - rr
	return Vector2i(rq, rr)


func cube_dist(a: Vector2i, b: Vector2i) -> int:
	var dq := b.x - a.x
	var dr := b.y - a.y
	var ds := -(dq + dr)
	return int((abs(dq) + abs(dr) + abs(ds)) / 2)


func in_bounds(q: int, r: int) -> bool:
	return q >= 0 and q < HexMap.MAP_W and r >= 0 and r < HexMap.MAP_H


func code_at(q: int, r: int) -> String:
	if not in_bounds(q, r):
		return ""
	return (grid[r] as String).substr(q, 1)


# ---------- selection & movement ----------
func toggle_selection() -> void:
	selected_index = 1 - selected_index
	var a = avatars[selected_index]
	_emit("Selected %s (now %d/2)." % [a["name"], selected_index + 1])


func select_avatar(i: int) -> void:
	if i == selected_index:
		return
	selected_index = i
	var a = avatars[i]
	_emit("Selected %s." % a["name"])


func selected_avatar():
	return avatars[selected_index]


func move_selected(dq: int, dr: int) -> void:
	var a = selected_avatar()
	var nq: int = a["q"] + dq
	var nr: int = a["r"] + dr
	if not in_bounds(nq, nr):
		_emit("Cannot move %s to (%d, %d): out of map." % [a["name"], nq, nr])
		return
	var c := code_at(nq, nr)
	if not HexMap.passable(c):
		_emit("Cannot move %s to (%d, %d): %s is not passable." % [a["name"], nq, nr, HexMap.name_of(c)])
		return
	a["q"] = nq
	a["r"] = nr
	_emit("%s moved to (%d, %d) - %s." % [a["name"], nq, nr, HexMap.name_of(c)])
	queue_redraw()


func _on_click(pos: Vector2) -> void:
	for i in range(avatars.size()):
		var a = avatars[i]
		var center := world_to_screen(hex_center(a["q"], a["r"]))
		if pos.distance_to(center) < AVATAR_RADIUS * zoom + 10:
			select_avatar(i)
			return
	var qr := world_to_qr(screen_to_world(pos))
	var a = selected_avatar()
	if qr.x == a["q"] and qr.y == a["r"]:
		_emit("%s is already there. Click a neighboring tile to move." % a["name"])
		return
	if not in_bounds(qr.x, qr.y):
		_emit("Clicked outside the map.")
		return
	var dist := cube_dist(Vector2i(a["q"], a["r"]), qr)
	if dist == 1:
		var c := code_at(qr.x, qr.y)
		if HexMap.passable(c):
			move_selected(qr.x - a["q"], qr.y - a["r"])
		else:
			_emit("Cannot move %s to (%d, %d): %s is not passable." % [a["name"], qr.x, qr.y, HexMap.name_of(c)])
	else:
		_emit("Tile (%d, %d) is not adjacent (distance %d). Click a neighboring tile to move." % [qr.x, qr.y, dist])


# ---------- camera ----------
func _begin_fit() -> void:
	if _auto_fit_pending and size.x > 10 and size.y > 10:
		_auto_fit_pending = false
		var width := HEX_SIZE * 1.5 * (HexMap.MAP_W - 1) + 2 * HEX_SIZE
		var height := HEX_SIZE * SQRT3 * (HexMap.MAP_H + (HexMap.MAP_W - 1) * 0.5)
		zoom = min(size.x / width, size.y / height) * 0.94
		offset = (size - Vector2(width, height) * zoom) * 0.5


func zoom_in() -> void:
	var old_zoom := zoom
	zoom = min(zoom * 1.25, 8.0)
	_zoom_around_center(old_zoom)
	_emit("Zoom in -> %.2f" % zoom)
	queue_redraw()


func zoom_out() -> void:
	var old_zoom := zoom
	zoom = max(zoom / 1.25, 0.2)
	_zoom_around_center(old_zoom)
	_emit("Zoom out -> %.2f" % zoom)
	queue_redraw()


func _zoom_around_center(old_zoom: float) -> void:
	var center := size * 0.5
	var world_at_center := (center - offset) / old_zoom
	offset = center - world_at_center * zoom


func pan(dx: float, dy: float) -> void:
	offset += Vector2(dx, dy)
	queue_redraw()


func _emit(msg: String) -> void:
	console_message.emit(msg)


# ---------- drawing ----------
func _draw() -> void:
	_begin_fit()
	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR)
	if grid.is_empty():
		return

	# 1) tile fills
	for r in range(HexMap.MAP_H):
		for q in range(HexMap.MAP_W):
			var c := code_at(q, r)
			var center := world_to_screen(hex_center(q, r))
			var s := HEX_SIZE * zoom
			var poly := _hex_corners(center, s)
			var col: Color = Color("#888888")
			if HexMap.CODES.has(c):
				col = HexMap.CODES[c]["color"]
			draw_colored_polygon(poly, col)
			draw_polyline(poly, Color(0.0, 0.0, 0.0, 0.22), 1.0, true)

	# 2) tile details
	for r in range(HexMap.MAP_H):
		for q in range(HexMap.MAP_W):
			var c := code_at(q, r)
			var center := world_to_screen(hex_center(q, r))
			var s := HEX_SIZE * zoom
			_draw_tile_detail(c, center, s)

	# 3) river overlay (double-width line through water cells)
	_draw_river_overlay()

	# 4) road overlay (connector lines through road/city/bridge tiles)
	_draw_roads()

	# 5) avatars
	for i in range(avatars.size()):
		_draw_avatar(avatars[i], i == selected_index)


func _hex_corners(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var ang := deg_to_rad(60.0 * float(i))
		pts.append(center + Vector2(cos(ang) * radius, sin(ang) * radius))
	pts.append(pts[0])
	return pts


func _draw_river_overlay() -> void:
	for r in range(HexMap.MAP_H):
		for q in range(HexMap.MAP_W):
			var c := code_at(q, r)
			if c in ["R", "E", "B"]:
				var other_list: Array = [[1, 0], [0, 1], [-1, 1], [1, -1], [-1, 0], [0, -1]]
				for d in other_list:
					var nq: int = q + d[0]
					var nr: int = r + d[1]
					if in_bounds(nq, nr):
						var other := code_at(nq, nr)
						if other in ["R", "E", "B"]:
							var a := world_to_screen(hex_center(q, r))
							var b := world_to_screen(hex_center(nq, nr))
							draw_line(a, b, Color("#1E4A7A"), max(7.0 * zoom, 3.0))
							draw_line(a, b, Color("#5FA3D6"), max(4.0 * zoom, 2.0))


func _draw_roads() -> void:
	for r in range(HexMap.MAP_H):
		for q in range(HexMap.MAP_W):
			var c := code_at(q, r)
			if c in ["O", "C"]:
				var a := world_to_screen(hex_center(q, r))
				for d in [[1, 0], [0, 1], [-1, 1], [1, -1], [-1, 0], [0, -1]]:
					var nq: int = q + d[0]
					var nr: int = r + d[1]
					if in_bounds(nq, nr):
						var other := code_at(nq, nr)
						if other in ["O", "C", "V", "B"]:
							var b := world_to_screen(hex_center(nq, nr))
							draw_line(a, b, Color("#5C3A1E"), max(7.0 * zoom, 3.0))
							draw_line(a, b, Color("#B57A3C"), max(4.0 * zoom, 2.0))


func _draw_tile_detail(code: String, center: Vector2, s: float) -> void:
	if code == "M":
		# white mountain: subtle grey mountain glyph
		var tri := PackedVector2Array([
			center + Vector2(-s * 0.42, s * 0.3),
			center + Vector2(0, -s * 0.42),
			center + Vector2(s * 0.42, s * 0.3),
		])
		draw_colored_polygon(tri, Color("#BDBDBD"))
		draw_line(center + Vector2(-s * 0.28, s * 0.1), center + Vector2(0, -s * 0.3), Color("#FFFFFF", 0.6), max(2.0 * zoom, 1.5))
	elif code == "H":
		draw_circle(center + Vector2(0, -s * 0.55), s * 0.18, Color("#FFFFFF", 0.4))
	elif code == "L" or code == "S":
		pass
	elif code == "W":
		# swamp dots
		for i in range(3):
			var ang := i * 2.094 + 0.5
			draw_circle(center + Vector2(cos(ang) * s * 0.32, sin(ang) * s * 0.32), max(2.5 * zoom, 1.5), Color("#20402B", 0.6))
	elif code == "R" or code == "E" or code == "B":
		pass  # drawn by river overlay
	elif code == "T":
		draw_line(center + Vector2(-s * 0.78, -s * 0.2), center + Vector2(s * 0.78, s * 0.2), Color("#3A3A3A"), max(5.0 * zoom, 3.0))
		draw_line(center + Vector2(-s * 0.78, -s * 0.2), center + Vector2(s * 0.78, s * 0.2), Color("#6E6E6E"), max(2.0 * zoom, 1.2))
	elif code == "P":
		draw_line(center + Vector2(-s * 0.78, -s * 0.2), center + Vector2(s * 0.78, s * 0.2), Color("#3A3A3A"), max(4.0 * zoom, 2.2))
		draw_line(center + Vector2(-s * 0.78, s * 0.2), center + Vector2(s * 0.78, s * 0.2), Color("#3A3A3A"), max(4.0 * zoom, 2.2))
	elif code == "V":
		draw_line(center + Vector2(-s * 0.72, 0), center + Vector2(s * 0.72, 0), Color("#C8A97E"), max(4.5 * zoom, 2.5))
	elif code == "B":
		draw_line(center + Vector2(-s * 0.78, 0), center + Vector2(s * 0.78, 0), Color("#D9D9D9"), max(4.0 * zoom, 2.0))
	elif code == "E":
		draw_line(center + Vector2(-s * 0.66, -s * 0.26), center + Vector2(s * 0.66, -s * 0.26), Color("#A8D4F0"), max(4.0 * zoom, 2.0))
		draw_line(center + Vector2(-s * 0.66, s * 0.26), center + Vector2(s * 0.66, s * 0.26), Color("#A8D4F0"), max(4.0 * zoom, 2.0))
	elif code == "C":
		draw_circle(center, s * 0.42, Color("#3D3D3D"))
		draw_rect(Rect2(center + Vector2(-s * 0.18, -s * 0.18), Vector2(s * 0.36, s * 0.36)), Color("#E0E0E0"))
	elif code == "O":
		pass  # road drawn by overlay
	else:
		pass


func _draw_avatar(a: Dictionary, selected: bool) -> void:
	var c := world_to_screen(hex_center(a["q"], a["r"]))
	var rad := AVATAR_RADIUS * zoom
	if selected:
		draw_circle(c, rad + 6 * zoom, Color("#FFFFFF"))
	draw_circle(c, rad, Color("#0E0E0E"))
	draw_circle(c, rad - 3.5 * zoom, a["color"])
	draw_string(ThemeDB.fallback_font, c + Vector2(-7.0 * zoom, -10.0 * zoom), a["name"].substr(-1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * zoom), Color("#111111"))
