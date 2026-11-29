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
    check(main.tiles.size() == 54, "map has 54 tiles (6x9)")
    var valid_types := [0, 1, 2, 3]
    var all_valid := true
    for key in main.tiles.keys():
        var parts: PackedStringArray = key.split(",")
        var q: int = parts[0].to_int()
        var r: int = parts[1].to_int()
        if q < 0 or q >= 9 or r < 0 or r >= 6 or not valid_types.has(main.tiles[key]):
            all_valid = false
    check(all_valid, "all tiles are in range with valid type")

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
    for q in range(9):
        for r in range(6):
            var c := Vector3i(q, r, -q - r)
            var px := HexMath.cube_to_pixel(c, 46.0, Vector2.ZERO)
            var back := HexMath.pixel_to_cube(px, 46.0, Vector2.ZERO)
            if back != c:
                ok = false
    check(ok, "pixel -> cube round-trip for all tiles")

    print("== avatar & movement ==")
    check(main.avatar_cube == Vector3i(4, 2, -6), "avatar starts at (4,2,-6)")
    var path: Array[Vector3i] = main.find_path(main.avatar_cube, Vector3i(8, 5, -13))
    check(path.size() == 7, "BFS path to corner (8,5) length 7 (got %d)" % path.size())
    check(main.is_valid_tile(Vector3i(8, 5, -13)), "(8,5) is valid")
    check(not main.is_valid_tile(Vector3i(9, 0, -9)), "(9,0) is invalid")
    check(not main.is_valid_tile(Vector3i(0, 6, -6)), "(0,6) is invalid")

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
    main.last_target_cube = Vector3i(0, 0, 0)
    main.has_last_target = true
    main.path_preview = main.find_path(main.avatar_cube, Vector3i(0, 0, 0))
    main.start_move(main.path_preview[0])
    frames = 0
    while main.is_moving and frames < 600:
        await process_frame
        frames += 1
    check(main.avatar_cube == Vector3i(0, 0, 0), "avatar walked the mouse-click path to (0,0,0), got (%d,%d,%d)" % [main.avatar_cube.x, main.avatar_cube.y, main.avatar_cube.z])
    check(main.turn == 8, "8 turns used (1 + 7), got %d" % main.turn)

    print("== off-map move is rejected ==")
    main.attempt_move(Vector3i(-1, 0, 1))  # from (0,0,0): q would be -1
    await process_frame
    check(main.avatar_cube == Vector3i(0, 0, 0), "off-map move rejected, avatar stays")
    check(main.invalid_flash_timer > 0.0, "invalid move flashed")

    print("== RESULT: failures=%d ==" % failures)
    quit(1 if failures > 0 else 0)
