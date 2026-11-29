extends SceneTree
## Headless integration test for the yHexGame prototype.
## Run with: godot --headless --script res://tests/test_hex_logic.gd

var failures := 0

func _initialize() -> void:
    var scene := load("res://scenes/Main.tscn")
    var main: Main = scene.instantiate() as Main
    root.add_child(main)
    _run(main)

func check(cond: bool, label: String) -> void:
    if cond:
        print("  PASS: " + label)
    else:
        print("  FAIL: " + label)
        failures += 1

func _run(main: Main) -> void:
    await process_frame

    print("== map construction ==")
    check(main.tiles.size() == 200, "map has 200 tiles (20x10)")
    var valid_types := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
    var all_valid := true
    for key in main.tiles.keys():
        var parts: PackedStringArray = key.split(",")
        var q: int = parts[0].to_int()
        var r: int = parts[1].to_int()
        var t: int = main.tiles[key]
        if q < 0 or q >= 20 or r < 0 or r >= 10 or not valid_types.has(t):
            all_valid = false
    check(all_valid, "all tiles are in range with valid type")

    print("== landscape classification ==")
    # Landscape enum order: FLAT HILL MOUNTAIN LAKE SEA SWAMP RIVER FORD BRIDGE TUNNEL MOUNTAIN_PASS SWAMP_PATH
    var pass_expected := [true, true, false, false, false, false, false, true, true, true, true, true]
    var classification_ok := true
    for i in range(12):
        if main.is_passable(i) != pass_expected[i]:
            classification_ok = false
    check(classification_ok, "passable = flat/hill/ford/bridge/tunnel/mountain pass/swamp path")

    print("== river edge rule ==")
    # Every river tile must border at least one passable tile.
    var river_count := 0
    var rivers_ok := true
    for q in range(20):
        for r in range(10):
            if main.tiles.get("%d,%d" % [q, r], -1) != 6:   # RIVER
                continue
            river_count += 1
            var bordered := false
            for dir in HexMath.DIRECTIONS:
                var nb := Vector3i(q + dir.x, r + dir.y, -(q + dir.x) - (r + dir.y))
                if main.is_passable_tile(nb):
                    bordered = true
                    break
            if not bordered:
                rivers_ok = false
    check(river_count > 0, "at least one RIVER tile exists (%d)" % river_count)
    check(rivers_ok, "all RIVER tiles border a passable tile")

    print("== passages exist ==")
    var passage_counts := {7: 0, 8: 0, 9: 0, 10: 0, 11: 0}
    for t in main.tiles.values():
        if passage_counts.has(t):
            passage_counts[t] += 1
    var passages_ok := true
    for type_idx in passage_counts.keys():
        if passage_counts[type_idx] < 1:
            passages_ok = false
    check(passages_ok, "at least one FORD, BRIDGE, TUNNEL, MOUNTAIN_PASS and SWAMP_PATH")

    print("== avatar home & target passability ==")
    check(main.is_passable_tile(Vector3i(4, 2, -6)), "avatar home (4,2) is passable")
    check(main.is_passable_tile(Vector3i(5, 2, -7)), "(5,2) is passable")
    check(main.is_passable_tile(Vector3i(19, 9, -28)), "(19,9) is passable")

    print("== hover tile resolution ==")
    var hover_cube := HexMath.cube_to_pixel(Vector3i(7, 3, -10), 42.0, main.origin)
    var hovered := main.tile_at_local_pos(hover_cube)
    check(hovered == Vector3i(7, 3, -10), "hover point resolves to tile (7,3), got (%d,%d,%d)" % [hovered.x, hovered.y, hovered.z])
    var far_cube := main.tile_at_local_pos(Vector2(-400.0, -400.0))
    check(far_cube == Vector3i(-1, -1, 1), "far-off point resolves to no tile")

    print("== cube math ==")
    var cube := HexMath.make_cube(2, 3)
    check(cube == Vector3i(2, 3, -5), "make_cube derives s = -q - r")
    var neighbors := HexMath.neighbors(Vector3i(4, 2, -6))
    check(neighbors.size() == 6, "6 neighbors")
    var correct := true
    for n in neighbors:
        if n.x + n.y + n.z != 0 or HexMath.distance(Vector3i(4, 2, -6), n) != 1:
            correct = false
    check(correct, "neighbors are distance 1 and satisfy q+r+s==0")
    check(HexMath.distance(Vector3i(0, 0, 0), Vector3i(2, 1, -3)) == 3, "distance basic case")
    # pixel round-trip
    var ok := true
    for q in range(20):
        for r in range(10):
            var c := Vector3i(q, r, -q - r)
            var px := HexMath.cube_to_pixel(c, 42.0, Vector2.ZERO)
            var back := HexMath.pixel_to_cube(px, 42.0, Vector2.ZERO)
            if back != c:
                ok = false
    check(ok, "pixel -> cube round-trip for all tiles")

    print("== avatar & movement ==")
    check(main.avatar_cube == Vector3i(4, 2, -6), "avatar starts at (4,2,-6)")
    var path: Array[Vector3i] = main.find_path(main.avatar_cube, Vector3i(19, 9, -28))
    check(path.size() > 0, "BFS path to corner (19,9) exists (got %d)" % path.size())
    var all_path_passable := true
    for p in path:
        if not main.is_passable_tile(p):
            all_path_passable = false
    check(all_path_passable, "BFS path only goes through passable tiles")
    check(main.is_valid_tile(Vector3i(19, 9, -28)), "(19,9) is valid (bounds)")
    check(not main.is_valid_tile(Vector3i(20, 0, -20)), "(20,0) is invalid")
    check(not main.is_valid_tile(Vector3i(0, 10, -10)), "(0,10) is invalid")

    print("== one-step keyboard move ==")
    main.attempt_move(Vector3i(1, 0, -1))
    check(main.is_moving, "move started")
    var frames := 0
    while main.is_moving and frames < 240:
        await process_frame
        frames += 1
    check(main.avatar_cube == Vector3i(5, 2, -7), "avatar moved right to (5,2,-7), got (%d,%d,%d)" % [main.avatar_cube.x, main.avatar_cube.y, main.avatar_cube.z])
    check(main.turn == 1, "turn counter incremented to 1")

    print("== path chase (mouse-like) ==")
    main.last_target_cube = Vector3i(19, 9, -28)
    main.has_last_target = true
    main.path_preview = main.find_path(main.avatar_cube, Vector3i(19, 9, -28))
    var expected_turns: int = 1 + main.path_preview.size()
    main.start_move(main.path_preview[0])
    frames = 0
    while main.is_moving and frames < 600:
        await process_frame
        frames += 1
    check(main.avatar_cube == Vector3i(19, 9, -28), "avatar walked the mouse-click path to (19,9), got (%d,%d,%d)" % [main.avatar_cube.x, main.avatar_cube.y, main.avatar_cube.z])
    check(main.turn == expected_turns, "turns = 1 + path (%d), got %d" % [expected_turns, main.turn])

    print("== off-map move is rejected ==")
    main.avatar_cube = Vector3i(0, 0, 0)
    main.avatar_pos = HexMath.cube_to_pixel(main.avatar_cube, 42.0, main.origin)
    main.avatar_target_cube = Vector3i(0, 0, 0)
    main.attempt_move(Vector3i(-1, 0, 1))  # q would be -1
    await process_frame
    check(main.avatar_cube == Vector3i(0, 0, 0), "off-map move rejected, avatar stays")
    check(main.invalid_flash_timer > 0.0, "invalid move flashed")

    print("== RESULT: failures=%d ==" % failures)
    quit(1 if failures > 0 else 0)
