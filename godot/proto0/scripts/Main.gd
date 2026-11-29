class_name Main
extends Control
## yHexGame prototype — hexagonal, turn-based strategic map.
##
## - 20 x 10 (columns x rows) of pointy-top hexagonal tiles (cube coordinates).
## - Landscape per ../../doc/proto0/landscape.md:
##     passable:     flat, hill
##     not passable: mountain, lake, sea, swamp
##     additional:   river (edge of passable hexes only), and passages over
##                   river/mountain/swamp: ford, bridge, tunnel, mountain pass,
##                   swamp path
## - User-controlled avatar moves one tile per turn (mouse click or
##   numeric keyboard). Only passable tiles are enterable.

const COLS := 20
const ROWS := 10
const HEX_SIZE := 42.0
const SQRT3 := 1.7320508075688772
const MAP_SEED := 20261129
const LEGEND_WIDTH := 204.0

enum Landscape {
    FLAT,        ## 0
    HILL,        ## 1
    MOUNTAIN,    ## 2
    LAKE,        ## 3
    SEA,         ## 4
    SWAMP,       ## 5
    RIVER,       ## 6
    FORD,        ## 7  -- passage over river
    BRIDGE,      ## 8  -- passage over river
    TUNNEL,      ## 9  -- passage over mountain
    MOUNTAIN_PASS, ## 10 -- passage over mountain
    SWAMP_PATH   ## 11 -- passage over swamp
}

const LANDSCAPE_COLORS := [
    Color("#3fa34d"),  # FLAT — green
    Color("#a97e3f"),  # HILL — tan-brown
    Color("#8d8b92"),  # MOUNTAIN — gray
    Color("#4d8ecf"),  # LAKE — mid blue
    Color("#27548f"),  # SEA — deep blue
    Color("#5a6e3e"),  # SWAMP — dark olive
    Color("#54b0e8"),  # RIVER — light blue
    Color("#e0c078"),  # FORD — sandy bed
    Color("#9a6a3f"),  # BRIDGE — wood
    Color("#6f5b4a"),  # TUNNEL — dark earth
    Color("#b8a06f"),  # MOUNTAIN PASS — warm tan rock
    Color("#7a6d4f"),  # SWAMP PATH — dark track
]
const LANDSCAPE_NAMES := [
    "FLAT", "HILL", "MOUNTAIN", "LAKE", "SEA", "SWAMP", "RIVER",
    "FORD", "BRIDGE", "TUNNEL", "MOUNTAIN PASS", "SWAMP PATH"
]

# Passable tiles — the 2 base passable types plus all 5 passage types.
const PASSABLE_INDICES := [
    Landscape.FLAT, Landscape.HILL,
    Landscape.FORD, Landscape.BRIDGE, Landscape.TUNNEL,
    Landscape.MOUNTAIN_PASS, Landscape.SWAMP_PATH
]

# Legend order: passable/passage types first, blocked types second.
const LEGEND_PASS := [Landscape.FLAT, Landscape.HILL, Landscape.FORD, Landscape.BRIDGE,
    Landscape.TUNNEL, Landscape.MOUNTAIN_PASS, Landscape.SWAMP_PATH]
const LEGEND_BLOCK := [Landscape.MOUNTAIN, Landscape.LAKE, Landscape.SEA, Landscape.SWAMP, Landscape.RIVER]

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

var tiles: Dictionary = {}      # "q,r" -> Landscape
var avatar_cube: Vector3i = Vector3i(4, 2, -6)
var avatar_pos: Vector2 = Vector2.ZERO
var avatar_target_pos: Vector2 = Vector2.ZERO
var avatar_target_cube: Vector3i = Vector3i(4, 2, -6)
var origin: Vector2 = Vector2.ZERO
var passable_home_tile := Vector3i(4, 2, -6)

var turn := 0
var is_moving := false
var path_preview: Array[Vector3i] = []
var last_target_cube: Vector3i = Vector3i(0, 0, 0)
var has_last_target := false
var invalid_flash_timer := 0.0

# HUD nodes (created in _ready)
var info_label: Label
var controls_label: Label
var hover_root: Control
var hover_label: Label

# --- static landscape helpers -------------------------------------------

static func is_passable(type: int) -> bool:
    return type in PASSABLE_INDICES

static func is_passage(type: int) -> bool:
    return type == Landscape.FORD or type == Landscape.BRIDGE or type == Landscape.TUNNEL or type == Landscape.MOUNTAIN_PASS or type == Landscape.SWAMP_PATH

# --- lifecycle ----------------------------------------------------------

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
    # Top-left HUD — title / info / controls
    var hud_root := Control.new()
    hud_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    hud_root.position = Vector2(14, 12)
    hud_root.size = Vector2(700, 92)

    var panel := ColorRect.new()
    panel.color = Color(0.055, 0.063, 0.09, 0.78)
    panel.size = Vector2(696, 88)
    hud_root.add_child(panel)

    var title := Label.new()
    title.text = "yHexGame  ·  20x10 hexagonal turn-based prototype"
    title.add_theme_font_size_override("font_size", 18)
    title.add_theme_color_override("font_color", Color("#ffd54a"))
    title.position = Vector2(16, 8)
    title.size = Vector2(664, 26)
    hud_root.add_child(title)

    info_label = _hud_label("", 15, Color.WHITE, Vector2(16, 38), Vector2(664, 22))
    hud_root.add_child(info_label)

    controls_label = _hud_label(
        "Mouse: click a tile (one step toward it)   |   Numpad: 4/6 left/right · 7/9 up-diagonals · 1/3 down-diagonals   |   R: reset   |   Q: quit",
        10, Color("#b8bcc8"), Vector2(16, 66), Vector2(664, 14))
    hud_root.add_child(controls_label)

    add_child(hud_root)

    # Right side — map legend
    var legend := Control.new()
    legend.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    legend.offset_left = -(LEGEND_WIDTH - 20.0)
    legend.offset_top = 12.0
    legend.offset_right = -12.0
    legend.offset_bottom = 396.0

    var legend_panel := ColorRect.new()
    legend_panel.color = Color(0.055, 0.063, 0.09, 0.82)
    legend_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    legend.add_child(legend_panel)

    var legend_title := Label.new()
    legend_title.text = "MAP LEGEND"
    legend_title.add_theme_font_size_override("font_size", 16)
    legend_title.add_theme_color_override("font_color", Color("#ffd54a"))
    legend_title.position = Vector2(16, 10)
    legend_title.size = Vector2(160, 24)
    legend.add_child(legend_title)

    var y := 40.0
    y = _legend_header(legend, "PASSABLE", y)
    for t in LEGEND_PASS:
        _legend_row(legend, t, y)
        y += 24.0
    y += 6.0
    y = _legend_header(legend, "BLOCKED", y)
    for t in LEGEND_BLOCK:
        _legend_row(legend, t, y)
        y += 24.0

    add_child(legend)

    # Hover tooltip — follows the pointer, shows the tile under it
    hover_root = Control.new()
    hover_root.position = Vector2(-9999.0, -9999.0)
    hover_root.size = Vector2(196, 30)
    hover_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var hover_bg := ColorRect.new()
    hover_bg.color = Color(0.04, 0.047, 0.075, 0.9)
    hover_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hover_root.add_child(hover_bg)

    hover_label = Label.new()
    hover_label.text = ""
    hover_label.clip_text = true
    hover_label.add_theme_font_size_override("font_size", 13)
    hover_label.add_theme_color_override("font_color", Color("#ffffff"))
    hover_label.position = Vector2(8, 6)
    hover_label.size = Vector2(180, 18)
    hover_root.add_child(hover_label)

    hover_root.hide()
    add_child(hover_root)

func _legend_header(parent: Control, text: String, y: float) -> float:
    var header := Label.new()
    header.text = text
    header.add_theme_font_size_override("font_size", 10)
    header.add_theme_color_override("font_color", Color("#8b90a0"))
    header.position = Vector2(16, y)
    header.size = Vector2(160, 14)
    parent.add_child(header)
    return y + 20.0

func _legend_row(parent: Control, type: int, y: float) -> void:
    var chip := Label.new()
    chip.text = "■"
    chip.add_theme_font_size_override("font_size", 13)
    chip.add_theme_color_override("font_color", LANDSCAPE_COLORS[type])
    chip.position = Vector2(16, y)
    chip.size = Vector2(18, 18)
    parent.add_child(chip)
    var name_lbl := Label.new()
    name_lbl.text = LANDSCAPE_NAMES[type]
    name_lbl.add_theme_font_size_override("font_size", 11)
    name_lbl.add_theme_color_override("font_color", Color("#cfd3dd"))
    name_lbl.position = Vector2(40, y + 1)
    name_lbl.size = Vector2(148, 16)
    parent.add_child(name_lbl)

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
        type_name = LANDSCAPE_NAMES[type_idx]
    var extra := ""
    if invalid_flash_timer > 0.0:
        extra = "   —  not passable!"
    info_label.text = "Turn: %d     Avatar: (q=%d, r=%d, s=%d)     Tile: %s%s" % [
        turn, avatar_cube.x, avatar_cube.y, avatar_cube.z, type_name, extra
    ]

# --- map generation ------------------------------------------------------

func rebuild_map() -> void:
    seed(MAP_SEED)   # deterministic test map
    tiles.clear()
    for q in range(COLS):
        for r in range(ROWS):
            tiles["%d,%d" % [q, r]] = Landscape.FLAT

    # Hills (passable)
    for i in range(24):
        var q := 2 + randi() % (COLS - 4)
        var r := 1 + randi() % (ROWS - 2)
        tiles["%d,%d" % [q, r]] = Landscape.HILL

    # Blocked regions
    _place_blob(Landscape.MOUNTAIN, 3, 5)
    _place_blob(Landscape.LAKE, 2, 4)
    _place_blob(Landscape.SWAMP, 2, 4)
    _place_sea()

    # Rivers on the edge of passable hexes
    var rivers: Array[Vector3i] = _place_rivers(5)

    # Passages over river / mountain / swamp
    if rivers.size() >= 2:
        tiles["%d,%d" % [rivers[0].x, rivers[0].y]] = Landscape.FORD
        tiles["%d,%d" % [rivers[1].x, rivers[1].y]] = Landscape.BRIDGE
    var mountain_tiles := _collect_type(Landscape.MOUNTAIN)
    if len(mountain_tiles) >= 1:
        tiles["%d,%d" % [mountain_tiles[0].x, mountain_tiles[0].y]] = Landscape.TUNNEL
    if len(mountain_tiles) >= 2:
        tiles["%d,%d" % [mountain_tiles[1].x, mountain_tiles[1].y]] = Landscape.MOUNTAIN_PASS
    var swamp_tiles := _collect_type(Landscape.SWAMP)
    if len(swamp_tiles) >= 1:
        tiles["%d,%d" % [swamp_tiles[0].x, swamp_tiles[0].y]] = Landscape.SWAMP_PATH

    # Guarantee the avatar home and BFS target are usable
    tiles["4,2"] = Landscape.FLAT
    tiles["5,2"] = Landscape.FLAT
    tiles["19,9"] = Landscape.FLAT

func _place_blob(type: int, count: int, size: int) -> void:
    for i in range(count):
        var q := 2 + randi() % (COLS - 4)
        var r := 1 + randi() % (ROWS - 3)
        var set: Array[Vector3i] = [Vector3i(q, r, -q - r)]
        tiles["%d,%d" % [q, r]] = type
        while set.size() < size:
            var cur: Vector3i = set[randi() % set.size()]
            var dir: Vector3i = HexMath.DIRECTIONS[randi() % 6]
            var nq := cur.x + dir.x
            var nr := cur.y + dir.y
            if nq < 1 or nq >= COLS - 1 or nr < 1 or nr >= ROWS - 2:
                continue
            var nb := Vector3i(nq, nr, -nq - nr)
            var dup := false
            for p in set:
                if p == nb:
                    dup = true
                    break
            if dup:
                continue
            tiles["%d,%d" % [nq, nr]] = type
            set.append(nb)

func _place_sea() -> void:
    # Sea strip along the bottom edge, away from the avatar home.
    var start_col := 1 + randi() % 3   # columns 1..3 to 3..5
    for q in range(start_col, start_col + 6):
        if q < 0 or q >= COLS:
            continue
        tiles["%d,%d" % [q, ROWS - 1]] = Landscape.SEA
        if randi() % 2 == 0:
            tiles["%d,%d" % [q, ROWS - 2]] = Landscape.SEA

func _place_rivers(count: int) -> Array[Vector3i]:
    # A river is only allowed on the edge of passable hexes: it sits one
    # step outside a passable tile, with a non-passable (or off-map) tile
    # on the other side — i.e. it borders a passable region.
    var rivers: Array[Vector3i] = []
    for i in range(count):
        var tries := 0
        while tries < 40:
            tries += 1
            var q := 1 + randi() % (COLS - 2)
            var r := 1 + randi() % (ROWS - 3)
            var t: int = tiles["%d,%d" % [q, r]]
            if not is_passable(t):
                continue
            var dir: Vector3i = HexMath.DIRECTIONS[randi() % 6]
            var nq := q + dir.x
            var nr := r + dir.y
            if nq < 0 or nq >= COLS or nr < 0 or nr >= ROWS:
                continue
            var nt: int = tiles["%d,%d" % [nq, nr]]
            if not is_passable(nt):
                continue
            # Other side must not be passable — keep the river on the edge
            var dq := nq + dir.x
            var dr := nr + dir.y
            var far_passable := false
            if dq >= 0 and dq < COLS and dr >= 0 and dr < ROWS:
                far_passable = is_passable(tiles["%d,%d" % [dq, dr]])
            if far_passable:
                continue
            tiles["%d,%d" % [nq, nr]] = Landscape.RIVER
            rivers.append(Vector3i(nq, nr, -nq - nr))
            break
    return rivers

func _collect_type(type: int) -> Array[Vector3i]:
    var result: Array[Vector3i] = []
    for q in range(COLS):
        for r in range(ROWS):
            if tiles.get("%d,%d" % [q, r], -1) == type:
                result.append(Vector3i(q, r, -q - r))
    return result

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
    # Top-left HUD at the top and the legend on the right — keep the grid clear of both
    var top_margin := 112.0
    var avail_w := visible_size.x - LEGEND_WIDTH - 16.0
    origin = Vector2(
        12.0 + (avail_w - 12.0 - grid_w) * 0.5 - min_pt.x,
        top_margin + (visible_size.y - top_margin - grid_h) * 0.5 - min_pt.y
    )

# --- tiles & movement ------------------------------------------------------

func is_valid_tile(cube: Vector3i) -> bool:
    return cube.x >= 0 and cube.x < COLS and cube.y >= 0 and cube.y < ROWS

func is_passable_tile(cube: Vector3i) -> bool:
    if not is_valid_tile(cube):
        return false
    return is_passable(tiles.get(tile_key(cube), -1))

func tile_key(cube: Vector3i) -> String:
    return "%d,%d" % [cube.x, cube.y]

func tile_at_local_pos(local_pos: Vector2) -> Vector3i:
    # Returns the cube under a canvas-local position, or (-1,-1,1) if none.
    var cube := HexMath.pixel_to_cube(local_pos, HEX_SIZE, origin)
    if not is_valid_tile(cube):
        return Vector3i(-1, -1, 1)
    var center := HexMath.cube_to_pixel(cube, HEX_SIZE, origin)
    if local_pos.distance_to(center) > HEX_SIZE:
        return Vector3i(-1, -1, 1)
    return cube

func neighbors_of(cube: Vector3i) -> Array[Vector3i]:
    var result: Array[Vector3i] = []
    for dir in HexMath.DIRECTIONS:
        var nb := HexMath.add(cube, dir)
        if is_passable_tile(nb):
            result.append(nb)
    return result

func find_path(from: Vector3i, to: Vector3i) -> Array[Vector3i]:
    if from == to:
        return []
    if not is_passable_tile(to):
        return []
    var came_from: Dictionary = {from: null}
    var frontier: Array[Vector3i] = [from]
    var found := false
    while frontier.size() > 0 and not found:
        var next_frontier: Array[Vector3i] = []
        for cur in frontier:
            for nb in HexMath.DIRECTIONS:
                var nb_cube := HexMath.add(cur, nb)
                if not is_passable_tile(nb_cube):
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
            var type_idx: int = tiles.get("%d,%d" % [q, r], Landscape.FLAT)
            var corners := HexMath.hexagon_corners(center, HEX_SIZE - 2.5)
            var polygon: PackedVector2Array = PackedVector2Array(corners)
            draw_colored_polygon(polygon, LANDSCAPE_COLORS[type_idx])
            for i in range(6):
                draw_line(corners[i], corners[(i + 1) % 6], Color("#20242e"), 2.0, true)
            # Passage band — reads as a crossing through a blocked feature
            if is_passage(type_idx):
                draw_line(
                    center - Vector2(HEX_SIZE * 0.55, 0),
                    center + Vector2(HEX_SIZE * 0.55, 0),
                    Color("#f5e6c8", 0.85), 4.0, true
                )
            # coordinate label (tiny, faint)
            draw_string(get_theme_default_font(), center - Vector2(0, 4), "%d,%d,%d" % [q, r, -q - r],
                HORIZONTAL_ALIGNMENT_CENTER, -1, 8, Color(0, 0, 0, 0.42))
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
    if not is_passable_tile(target):
        flash_invalid()
        return
    # keyboard move cancels mouse destination
    has_last_target = false
    path_preview = []
    start_move(target)

func start_move(target_cube: Vector3i) -> void:
    if is_moving:
        return
    if not is_passable_tile(target_cube):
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

func _update_hover() -> void:
    if hover_root == null:
        return
    var local_pos := get_canvas_transform().affine_inverse() * get_global_mouse_position()
    var cube := tile_at_local_pos(local_pos)
    if cube.x < 0:
        hover_root.hide()
        return
    var t: int = tiles.get(tile_key(cube), -1)
    if t < 0:
        hover_root.hide()
        return
    var passable := is_passable(t)
    hover_label.text = "%s · %s" % [LANDSCAPE_NAMES[t], "passable" if passable else "blocked"]
    var label_w: float = 24.0 + float(LANDSCAPE_NAMES[t].length()) * 7.5
    if label_w > 168.0:
        label_w = 168.0
    hover_root.size = Vector2(label_w, 30)
    hover_root.position = local_pos + Vector2(18, -34)
    hover_root.show()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        _update_hover()
        return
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
        var cube := tile_at_local_pos(local_pos)
        if cube.x < 0:
            has_last_target = false
            path_preview = []
            queue_redraw()
            return
        if not is_passable_tile(cube):
            has_last_target = false
            path_preview = []
            flash_invalid()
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
