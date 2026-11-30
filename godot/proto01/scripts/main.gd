extends Control

const CONSOLE_MAX_LINES := 200

@onready var _map_view: MapView = $MapView
@onready var _console: TextEdit = $SidePanel/SideInner/Console
@onready var _avatar_label: Label = $SidePanel/SideInner/AvatarLabel
@onready var _status_label: Label = $SidePanel/SideInner/StatusLabel

func _ready() -> void:
	_map_view.console_message.connect(_on_map_console)
	$SidePanel/SideInner/ZoomRow/ZoomInBtn.pressed.connect(_on_zoom_in)
	$SidePanel/SideInner/ZoomRow/ZoomOutBtn.pressed.connect(_on_zoom_out)
	$SidePanel/SideInner/PanRow/PanUpBtn.pressed.connect(_on_pan_up)
	$SidePanel/SideInner/PanRow/PanDownBtn.pressed.connect(_on_pan_down)
	$SidePanel/SideInner/PanRow/PanLeftBtn.pressed.connect(_on_pan_left)
	$SidePanel/SideInner/PanRow/PanRightBtn.pressed.connect(_on_pan_right)
	$SidePanel/SideInner/LoadSaveRow/LoadBtn.pressed.connect(_on_load)
	$SidePanel/SideInner/LoadSaveRow/SaveBtn.pressed.connect(_on_save)
	$SidePanel/SideInner/LegendLabel.text = HexMap.legend_text()
	$SidePanel/SideInner/TitleLabel.text = "HEXAGEN"
	_on_map_console("Hexagen prototype - proto01")
	_map_view.reveal_help()
	_update_status()

func _on_map_console(msg: String) -> void:
	_console.text = (_console.text + ("
" if _console.text != "" else "") + msg).strip_edges()
	var lines := _console.text.split("\n")
	if lines.size() > CONSOLE_MAX_LINES:
		lines = lines.slice(lines.size() - CONSOLE_MAX_LINES, lines.size())
		_console.text = "\n".join(lines)
	_console.scroll_vertical = 1e15
	_update_status()

func _update_status() -> void:
	var a = _map_view.selected_avatar()
	_avatar_label.text = "Selected: %s (%d, %d)" % [a["name"], a["q"], a["r"]]
	_status_label.text = "Map %d x %d - %s" % [HexMap.MAP_W, HexMap.MAP_H, _map_view.header if _map_view.header != "" else "(default)"]

func _on_zoom_in() -> void:
	_map_view.zoom_in()

func _on_zoom_out() -> void:
	_map_view.zoom_out()

func _on_pan_up() -> void:
	_map_view.pan(0, 60)

func _on_pan_down() -> void:
	_map_view.pan(0, -60)

func _on_pan_left() -> void:
	_map_view.pan(60, 0)

func _on_pan_right() -> void:
	_map_view.pan(-60, 0)

func _on_load() -> void:
	_map_view.reload_map()

func _on_save() -> void:
	_map_view.save_map()
