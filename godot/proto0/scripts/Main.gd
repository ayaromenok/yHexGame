class_name Main
extends Control
## yHexGame prototype — hexagonal, turn-based strategic map.
##
## - 6 rows x 9 columns of pointy-top hexagonal tiles (cube coordinates).
## - 4 random tile types: green, yellow, blue, white.
## - User-controlled avatar moves one tile per turn (mouse click or
##   numeric keyboard).

const COLS := 9
const ROWS := 6
const HEX_SIZE := 46.0
const SQRT3 := 1.7320508075688772

enum TileType { GREEN, YELLOW, BLUE, WHITE }

const TILE_COLORS := [
    Color("3fa34d"),
    Color("e8c53a"),
    Color("3d7bd6"),
    Color("e9e9e9"),
]
const TILE_NAMES := ["GREEN", "YELLOW", "BLUE", "WHITE"]
# numpad / digit keys -> axial direction to move (pointy-top orientation)
const DIR_KEYS := {
    KEY_4: Vector3i(-1, 0, 1),   # left
    KEY_6: Vector3i(1, 0, -1),   # right
    KEY_7: Vector3i(0, -1, 1),   # up-left
    KEY_9: Vector3i(1, -1, 0),   # up-right
    KEY_1: Vector3i(0, 1, -1),   # down-left
    KEY_3: Vector3i(-1, 1, 0),   # down-right
    KEY_KP_4: Vector3i(-1, 0, 1),
    KEY_KP_6: Vector3i(1, 0, -1),
    KEY_KP_7: Vector3i(0, -1, 1),
    KEY_KP_9: Vector3i(1, -1, 0),
    KEY_KP_1: Vector3i(0, 1, -1),
    KEY_KP_3: Vector3i(-1, 1, 0),
}

var tiles: Dictionary = {}      # "q,r" -> TileType
var avatar_cube: Vector3i = Vector3i(4, 2, -6)
var avatar_pos: Vector2 = Vector2.ZERO
var avatar_target_pos: Vector2 = Vector2.ZERO
var avatar_target_cube: Vector3i = Vector3i(4, 2, -6)
var origin: Vector2 = Vector2.ZERO

var turn := 0
var is_moving := false
var path_preview: Array[Vector3i] = []
var last_target_cube: Vector3i = Vector3i(0, 0, 0)
var has_last_target := false
var invalid_flash_timer := 0.0

# HUD nodes (created in _ready)
var info_label: Label
var controls_label: Label

func _ready() -> void:
    rebuild_map()
    layout_origin()
    avatar_cube = Vector3i(4, 2, -6)
    avatar_pos = HexMath.cube_to_pixel(avatar_cube, HEX_SIZE, origin)
    avatar_target_pos = avatar_pos
    avatar_target_cube = avatar_cube
    _make_hud()
    _update_hud()
    queue_redraw()

func _make_hud() -> void:
    var hud_root := Control.new()
    hud_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    hud_root.position = Vector2(14, 12)
    hud_root.size = Vector2(740, 116)

    var panel := ColorRect.new()
    panel.color = Color(0.055, 0.063, 0.09, 0.78)
    panel.size = Vector2(736, 112)
    hud_root.add_child(panel)

    var title := Label.new()
    title.text = "yHexGame  ·  hexagonal turn-based prototype"
    title.add_theme_font_size_override("font_size", 20)
    title.add_theme_color_override("font_color", Color("#ffd54a"))
    title.position = Vector2(16, 8)
    title.size = Vector2(704, 28)
    hud_root.add_child(title)

    info_label = _hud_label("", 15, Color.WHITE, Vector2(16, 40), Vector2(704, 22))
    hud_root.add_child(info_label)

    # Legend (colored chip + name per tile type)
    for i in range(4):
        var x := 16.0 + i * 168.0
        var chip := _hud_label("■", 15, TILE_COLORS[i], Vector2(x, 70), Vector2(20, 18))
        hud_root.add_child(chip)
        var name_lbl := _hud_label(TILE_NAMES[i], 12, Color("#cfd3dd"), Vector2(x + 22.0, 71), Vector2(140, 16))
        hud_root.add_child(name_lbl)

    controls_label = _hud_label(
        "Mouse: click a tile (one step toward it)   |   Numpad: 4/6 left/right · 7/9 up-diagonals · 1/3 down-diagonals   |   R: reset   |   Q: quit",
        11, Color("#b8bcc8"), Vector2(16, 96), Vector2(704, 14))
    hud_root.add_child(controls_label)

    add_child(hud_root)

func _hud_label(text: String, font_size: int, color: Color, pos: Vector2, size: Vector2) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.position = pos
    label.size = size
    return label

func _update_hud() -> void:
    if info_label == null:
        return
    var type_idx: int = tiles.get("%d,%d" % [avatar_cube.x, avatar_cube.y], -1)
    var type_name := "?"
    if type_idx >= 0:
        type_name = TILE_NAMES[type_idx]
    var extra := ""
    if invalid_flash_timer > 0.0:
        extra = "   —  not a valid tile!"
    info_label.text = "Turn: %d     Avatar: (q=%d, r=%d, s=%d)     Tile: %s%s" % [
        turn, avatar_cube.x, avatar_cube.y, avatar_cube.z, type_name, extra
    ]

func rebuild_map() -> void:
    randomize()
    tiles.clear()
    for q in range(COLS):
        for r in range(ROWS):
            tiles["%d,%d" % [q, r]] = randi() % 4

func layout_origin() -> void:
    var visible_size := get_viewport().get_visible_rect().size
    var min_pt := Vector2(INF, INF)
    var max_pt := Vector2(-INF, -INF)
    for q in range(COLS):
        for r in range(ROWS):
            var c := HexMath.cube_to_pixel(Vector3i(q, r, -q - r), HEX_SIZE, Vector2.ZERO)
            min_pt = min_pt.min(Vector2(c.x - HEX_SIZE * SQRT3 * 0.5, c.y - HEX_SIZE))
            max_pt = max_pt.max(Vector2(c.x + HEX_SIZE * SQRT3 * 0.5, c.y + HEX_SIZE))
    var grid_w := max_pt.x - min_pt.x
    var grid_h := max_pt.y - min_pt.y
    # HUD sits at the top; keep the grid in the remaining area
    var top_margin := 134.0
    origin = Vector2(
        (visible_size.x - grid_w) * 0.5 - min_pt.x,
        top_margin + (visible_size.y - top_margin - grid_h) * 0.5 - min_pt.y
    )

func is_valid_tile(cube: Vector3i) -> bool:
    return cube.x >= 0 and cube.x < COLS and cube.y >= 0 and cube.y < ROWS

func tile_key(cube: Vector3i) -> String:
    return "%d,%d" % [cube.x, cube.y]

func neighbors_of(cube: Vector3i) -> Array[Vector3i]:
    var result: Array[Vector3i] = []
    for dir in HexMath.DIRECTIONS:
        var nb := HexMath.add(cube, dir)
        if is_valid_tile(nb):
            result.append(nb)
    return result

func find_path(from: Vector3i, to: Vector3i) -> Array[Vector3i]:
    if from == to:
        return []
    if not is_valid_tile(to):
        return []
    var came_from: Dictionary = {from: null}
    var frontier: Array[Vector3i] = [from]
    var found := false
    while frontier.size() > 0 and not found:
        var next_frontier: Array[Vector3i] = []
        for cur in frontier:
            for nb in HexMath.DIRECTIONS:
                var nb_cube := HexMath.add(cur, nb)
                if not is_valid_tile(nb_cube):
                    continue
                if came_from.has(nb_cube):
                    continue
                came_from[nb_cube] = cur
                if nb_cube == to:
                    found = true
                    break
                next_frontier.append(nb_cube)
            if found:
                break
        frontier = next_frontier
    if not found:
        return []
    var path: Array[Vector3i] = []
    var cur := to
    while cur != from:
        path.append(cur)
        cur = came_from[cur]
    path.reverse()
    return path

func _draw() -> void:
    # Background (big enough to cover the visible canvas)
    draw_rect(Rect2(-6000, -6000, 12000, 12000), Color("#14161d"))
    # Tiles
    for q in range(COLS):
        for r in range(ROWS):
            var cube := Vector3i(q, r, -q - r)
            var center := HexMath.cube_to_pixel(cube, HEX_SIZE, origin)
            var type_idx: int = tiles.get("%d,%d" % [q, r], 0)
            var corners := HexMath.hexagon_corners(center, HEX_SIZE - 2.5)
            var polygon: PackedVector2Array = PackedVector2Array(corners)
            draw_colored_polygon(polygon, TILE_COLORS[type_idx])
            for i in range(6):
                draw_line(corners[i], corners[(i + 1) % 6], Color("#20242e"), 2.0, true)
            # coordinate label (tiny, faint)
            draw_string(get_theme_default_font(), center - Vector2(0, 4), "%d,%d,%d" % [q, r, -q - r],
                HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0, 0, 0, 0.42))
    # highlight reachable neighbor tiles
    if not is_moving:
        for nb in neighbors_of(avatar_cube):
            var center := HexMath.cube_to_pixel(nb, HEX_SIZE, origin)
            var corners := HexMath.hexagon_corners(center, HEX_SIZE - 5.0)
            for i in range(6):
                draw_line(corners[i], corners[(i + 1) % 6], Color("#ffd54a"), 3.0, true)
    # path preview dots
    for i in range(path_preview.size()):
        var cube := path_preview[i]
        var center := HexMath.cube_to_pixel(cube, HEX_SIZE, origin)
        draw_circle(center, 5.0, Color("#ffffff", 0.55))
        if i == 0:
            draw_circle(center, 9.0, Color("#ffd54a", 0.9))
    # avatar
    var ring_color := Color("#ffd54a")
    if is_moving:
        ring_color = Color("#ffe98a")
    draw_circle(avatar_pos, 20.0, ring_color)
    draw_circle(avatar_pos, 16.0, Color("#1b1e26"))
    draw_circle(avatar_pos, 6.0, Color("#ffd54a"))
    # blocked flash ring
    if invalid_flash_timer > 0.0:
        draw_arc(avatar_pos, 27.0, 0.0, TAU, 40, Color("#ff5252", 0.9), 4.0)

func _process(delta: float) -> void:
    if invalid_flash_timer > 0.0:
        invalid_flash_timer -= delta
        if invalid_flash_timer <= 0.0:
            invalid_flash_timer = 0.0
            _update_hud()
        queue_redraw()
    if is_moving:
        var dist := avatar_pos.distance_to(avatar_target_pos)
        var step := 1050.0 * delta
        if dist <= step:
            avatar_pos = avatar_target_pos
            avatar_cube = avatar_target_cube
            turn += 1
            is_moving = false
            after_move()
        else:
            avatar_pos = avatar_pos.move_toward(avatar_target_pos, step)
        queue_redraw()

func attempt_move(dir: Vector3i) -> void:
    if is_moving:
        return
    var target := HexMath.add(avatar_cube, dir)
    if not is_valid_tile(target):
        flash_invalid()
        return
    # keyboard move cancels mouse destination
    has_last_target = false
    path_preview = []
    start_move(target)

func start_move(target_cube: Vector3i) -> void:
    if is_moving:
        return
    if not is_valid_tile(target_cube):
        flash_invalid()
        return
    avatar_target_cube = target_cube
    avatar_target_pos = HexMath.cube_to_pixel(target_cube, HEX_SIZE, origin)
    is_moving = true
    queue_redraw()

func after_move() -> void:
    _update_hud()
    # If a mouse destination was requested and we haven't reached it, keep going
    if has_last_target and avatar_cube != last_target_cube:
        var path := find_path(avatar_cube, last_target_cube)
        if path.size() > 0:
            path_preview = path
            start_move(path[0])
            return
    has_last_target = false
    path_preview = []
    queue_redraw()

func flash_invalid() -> void:
    invalid_flash_timer = 0.45
    _update_hud()
    queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        var key: int = event.keycode
        if key == KEY_R:
            rebuild_map()
            avatar_cube = Vector3i(4, 2, -6)
            avatar_pos = HexMath.cube_to_pixel(avatar_cube, HEX_SIZE, origin)
            avatar_target_pos = avatar_pos
            avatar_target_cube = avatar_cube
            turn = 0
            path_preview = []
            has_last_target = false
            invalid_flash_timer = 0.0
            is_moving = false
            _update_hud()
            queue_redraw()
            return
        if key == KEY_Q or key == KEY_ESCAPE:
            get_tree().quit()
            return
        if DIR_KEYS.has(key):
            attempt_move(DIR_KEYS[key])
            return
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if is_moving:
            return
        var local_pos := get_canvas_transform().affine_inverse() * get_global_mouse_position()
        var cube := HexMath.pixel_to_cube(local_pos, HEX_SIZE, origin)
        if not is_valid_tile(cube):
            has_last_target = false
            path_preview = []
            queue_redraw()
            return
        if cube == avatar_cube:
            return
        last_target_cube = cube
        has_last_target = true
        var path := find_path(avatar_cube, cube)
        if path.size() == 0:
            flash_invalid()
            return
        path_preview = path
        start_move(path[0])
