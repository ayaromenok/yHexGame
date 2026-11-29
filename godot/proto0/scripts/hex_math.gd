class_name HexMath
extends RefCounted
## Hexagonal (cube-coordinate) math helpers.
##
## A cube coordinate is a Vector3i(q, r, s) with q + r + s == 0.
## The map is represented in axial coordinates (q, r); s is always
## derived as s = -q - r so the 2D map stores only q and r.

const SQRT3 := 1.7320508075688772

## The six neighbor directions as cube-coordinate steps, in a fixed order.
const DIRECTIONS: Array[Vector3i] = [
    Vector3i(1, 0, -1),   # 0: right
    Vector3i(1, -1, 0),   # 1: up-right
    Vector3i(0, -1, 1),   # 2: up-left
    Vector3i(-1, 0, 1),   # 3: left
    Vector3i(-1, 1, 0),   # 4: down-right
    Vector3i(0, 1, -1)    # 5: down-left
]

static func make_cube(q: int, r: int) -> Vector3i:
    return Vector3i(q, r, -q - r)

static func is_valid_cube(cube: Vector3i) -> bool:
    return cube.x + cube.y + cube.z == 0

static func add(a: Vector3i, b: Vector3i) -> Vector3i:
    return Vector3i(a.x + b.x, a.y + b.y, a.z + b.z)

static func distance(a: Vector3i, b: Vector3i) -> int:
    return (abs(a.x - b.x) + abs(a.y - b.y) + abs(a.z - b.z)) / 2

static func neighbors(cube: Vector3i) -> Array[Vector3i]:
    var result: Array[Vector3i] = []
    for dir in DIRECTIONS:
        result.append(add(cube, dir))
    return result

## Axial coordinate -> pixel center. Pointy-top hexagons in an
## axis-aligned (rectangular) layout: odd rows are shifted half a cell
## to the right, even rows stay left-aligned.
static func cube_to_pixel(cube: Vector3i, size: float, origin: Vector2) -> Vector2:
    var row_shift := 0.5 if cube.y % 2 == 1 else 0.0
    var x := origin.x + size * SQRT3 * (cube.x + row_shift)
    var y := origin.y + size * 1.5 * cube.y
    return Vector2(x, y)

## Pixel (relative to origin) -> nearest cube coordinate.
static func pixel_to_cube(pos: Vector2, size: float, origin: Vector2) -> Vector3i:
    var x := pos.x - origin.x
    var y := pos.y - origin.y
    var r := roundi(y / (size * 1.5))
    var row_shift := 0.5 if r % 2 == 1 else 0.0
    var q := roundi(x / (size * SQRT3) - row_shift)
    return Vector3i(q, r, -q - r)

static func cube_round(q: float, r: float) -> Vector3i:
    var s := -q - r
    var rq: int = roundi(q)
    var rr: int = roundi(r)
    var rs: int = roundi(s)
    var dq := absf(rq - q)
    var dr := absf(rr - r)
    var ds := absf(rs - s)
    if dq > dr and dq > ds:
        rq = -rr - rs
    elif dr > ds:
        rr = -rq - rs
    # else keep s; s = -rq - rr
    return Vector3i(rq, rr, -rq - rr)

## Pointy-top hexagon corner at index i (i in 0..5), relative to a center.
static func hexagon_corners(center: Vector2, size: float) -> Array[Vector2]:
    var corners: Array[Vector2] = []
    for i in range(6):
        var angle_deg := 60.0 * i - 30.0
        var angle := deg_to_rad(angle_deg)
        corners.append(center + Vector2(size * cos(angle), size * sin(angle)))
    return corners
