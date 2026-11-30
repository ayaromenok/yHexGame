extends RefCounted
class_name HexMap

# Hex map data: loaded from res://map.txt (first line = "YYYYMMDDHHMM" header,
# then MAP_H rows of MAP_W capital-latin-char codes).

const MAP_W = 20
const MAP_H = 20

const FLOAT_TOP_SQRT3 = 1.7320508075688772

# Landscape codes (capital latin chars). First letter = main type.
# Passability: F,H,T,P,V,E,B,C,O are passable; M,L,S,W,R are not.
const CODES := {
	"F": {"name": "FLAT",        "color": Color("#43A047"), "passable": true,  "desc": "Passable"},
	"H": {"name": "HILL",        "color": Color("#9CCC65"), "passable": true,  "desc": "Passable"},
	"M": {"name": "MOUNTAIN",    "color": Color("#F5F5F0"), "passable": false, "desc": "Blocked"},
	"L": {"name": "LAKE",        "color": Color("#5FB3E0"), "passable": false, "desc": "Blocked"},
	"S": {"name": "SEA",         "color": Color("#2B5A9B"), "passable": false, "desc": "Blocked"},
	"W": {"name": "SWAMP",       "color": Color("#3D6B4A"), "passable": false, "desc": "Blocked"},
	"R": {"name": "RIVER",       "color": Color("#4D8AC0"), "passable": false, "desc": "Blocked"},
	"T": {"name": "TUNNEL",      "color": Color("#F5F5F0"), "passable": true,  "desc": "Tunnel over MOUNTAIN (pass)"},
	"P": {"name": "MOUNTAIN PASS","color": Color("#F5F5F0"), "passable": true,  "desc": "Pass over MOUNTAIN"},
	"V": {"name": "SWAMP PASS",  "color": Color("#3D6B4A"), "passable": true,  "desc": "Pass over SWAMP"},
	"E": {"name": "FORD",        "color": Color("#5FB3E0"), "passable": true,  "desc": "Ford over RIVER"},
	"B": {"name": "BRIDGE",      "color": Color("#5FB3E0"), "passable": true,  "desc": "Bridge over RIVER"},
	"C": {"name": "CITY",        "color": Color("#8A8A8A"), "passable": true,  "desc": "City"},
	"O": {"name": "ROAD",        "color": Color("#8B5A2B"), "passable": true,  "desc": "Road"},
}

static func header_now() -> String:
	# "YYYY-MM-DDTHH:MM:SS" -> "YYYYMMDDHHMM"
	var t := Time.get_datetime_string_from_system()
	return t.replace("-", "").replace(":", "").replace("T", "").replace(" ", "").left(12)

static func default_grid() -> Array:
	var rows := []
	rows.append("MPMMMMHHHHHFFFFFFFFF")
	rows.append("TMRRMHHHHHFFFFFFFFFF")
	rows.append("MMMRRRHHHFFFFFFFFFFF")
	rows.append("MMMHHRERFFFFFFFFFFFF")
	rows.append("MMHHHHHRRFFFFFFLLLFF")
	rows.append("MHHHHHFFRRFFFFFLLLFF")
	rows.append("HHHHHFFFFRRFFFFLFFFF")
	rows.append("HHHHFFFFFFRRFFFFFFFF")
	rows.append("HHHFFFFFFFFRRFFFFFFF")
	rows.append("HHFFCVVVOOOOBBRFFFFF")
	rows.append("HFFFCWWWFFFFFORRFFFF")
	rows.append("FFFFFFWFFFFFFOFRRFFF")
	rows.append("FFFFFFFFFFFFFOFFRRFF")
	rows.append("FFFFFFFFFFFFFOOFFRRS")
	rows.append("FFFFFFFFFFFFFFCFFFSS")
	rows.append("FFFFFFFFFFFFFFFFFSSS")
	rows.append("FFFFFFFFFFFFFFFFSSSS")
	rows.append("FFFFFFFFFFFFFFFSSSSS")
	rows.append("FFFFFFFFFFFFFFSSSSSS")
	rows.append("FFFFFFFFFFFFFSSSSSSS")
	return rows

static func is_valid_char(ch: String) -> bool:
	return CODES.has(ch)

# Returns {ok, rows, header, error}. rows is Array[String] (20 strings x 20 chars).
static func load(path: String) -> Dictionary:
	var result := {"ok": false, "rows": [], "header": "", "error": ""}
	if not FileAccess.file_exists(path):
		result["error"] = "map file not found: " + path
		return result
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		result["error"] = "cannot open map file"
		return result
	var text := f.get_as_text()
	f.close()
	var lines := text.split("\n", false)
	if not lines.is_empty() and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	if lines.is_empty():
		result["error"] = "map file is empty"
		return result
	result["header"] = str(lines[0]).strip_edges()
	if result["header"].length() != 12 or not _is_digits(result["header"]):
		result["error"] = "bad header '" + result["header"] + "' (expected YYYYMMDDHHMM)"
		return result
	var rows := lines.slice(1)
	if rows.size() != MAP_H:
		result["error"] = "expected %d rows, got %d" % [MAP_H, rows.size()]
		return result
	for i in range(rows.size()):
		var row := String(rows[i]).strip_edges()
		if row.length() != MAP_W:
			result["error"] = "row %d has %d chars (expected %d)" % [i, row.length(), MAP_W]
			return result
		for j in range(row.length()):
			if not is_valid_char(row.substr(j, 1)):
				result["error"] = "row %d col %d: unknown code '%s'" % [i, j, row.substr(j, 1)]
				return result
		rows[i] = row
	result["rows"] = rows
	result["ok"] = true
	return result

static func save(path: String, rows: Array) -> String:
	# rows: Array[String] of 20 strings x 20 chars. Returns "" on success, else error message.
	if rows.size() != MAP_H:
		return "cannot save: expected %d rows, got %d" % [MAP_H, rows.size()]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "cannot open for writing: " + path
	f.store_line(header_now())
	for i in range(MAP_H):
		f.store_line(rows[i])
	f.close()
	return ""

static func _is_digits(s: String) -> bool:
	for i in range(s.length()):
		var c := s.substr(i, 1)
		if c < "0" or c > "9":
			return false
	return true

static func passable(code: String) -> bool:
	var e = CODES.get(code, null)
	if e == null:
		return false
	return e["passable"]

static func name_of(code: String) -> String:
	var e = CODES.get(code, null)
	return e["name"] if e != null else "UNKNOWN"

static func legend_text() -> String:
	var lines: Array[String] = []
	for key in CODES.keys():
		var e = CODES[key]
		var mark := "(pass)" if e["passable"] else "(blocked)"
		lines.append("%s  %-16s %s" % [key, e["name"], mark])
	lines.sort()
	return "
".join(lines)
