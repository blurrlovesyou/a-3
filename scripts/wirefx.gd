class_name WireFx
extends Node2D
# purely decorative effects for the wire game (nothing here changes how it plays):
#  - little bright data pulses that run along the wires
#  - status lamps above every server (green = where you are, amber = next, dark red = already hacked)
# the wire game adds this node to its 'world' node, so it scrolls with the wires.

const PULSE_COLOR := Color(0.55, 1.0, 0.9)
const PULSE_COUNT := 26
const PULSE_SPEED := 130.0           # pixels per second
const TRAIL := 6                     # squares behind the head
const TRAIL_GAP := 5.0               # pixels between the squares
const LAMP_COLORS := {
	"hacked": Color(0.45, 0.08, 0.08),
	"here": Color(0.25, 1.0, 0.45),
	"next": Color(1.0, 0.7, 0.2),
	"later": Color(0.25, 0.45, 0.8),
}

var game: Control
var _walkers: Array[Dictionary] = []
var _cells: Array[Vector2i] = []
var _cells_cam := -99999.0
var _time := 0.0


func setup(wire_game: Control) -> void:
	game = wire_game
	for i in PULSE_COUNT:
		_walkers.append({"active": false, "history": PackedVector2Array(), "dist": 0.0})


func _process(delta: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	_time += delta
	var cam: float = -get_parent().position.x
	if absf(cam - _cells_cam) > 150.0:
		_refresh_cells(cam)
	for walker in _walkers:
		_step(walker, delta)
	queue_redraw()


func _refresh_cells(cam: float) -> void:
	_cells_cam = cam
	_cells.clear()
	var wires: TileMapLayer = game.wires
	for cell in wires.get_used_cells():
		var x := wires.map_to_local(cell).x
		if x < cam - 80.0 or x > cam + 700.0:
			continue
		var kind: String = game._kind(cell)
		if kind == "straight" or kind == "curve" or kind == "cross":
			_cells.append(cell)


func _start(walker: Dictionary) -> void:
	if _cells.is_empty():
		walker["active"] = false
		return
	var cell: Vector2i = _cells.pick_random()
	walker["active"] = true
	walker["cell"] = cell
	walker["dir"] = Vector2i.ZERO
	walker["t"] = 1.0                      # forces the first step to pick a direction
	walker["from"] = game.wires.map_to_local(cell)
	walker["to"] = walker["from"]
	walker["history"] = PackedVector2Array()
	walker["life"] = randf_range(2.5, 7.0)
	walker["wait"] = randf_range(0.0, 2.0) if walker.get("started", false) == false else 0.0
	walker["started"] = true


func _step(walker: Dictionary, delta: float) -> void:
	if not walker["active"]:
		_start(walker)
		return
	if walker["wait"] > 0.0:
		walker["wait"] -= delta
		return
	walker["life"] -= delta
	if walker["life"] <= 0.0:
		walker["active"] = false
		return

	walker["t"] += PULSE_SPEED * delta / 16.0
	while walker["t"] >= 1.0:
		walker["t"] -= 1.0
		var cell: Vector2i = walker["cell"]
		var dir: Vector2i = walker["dir"]
		var options: Array[Vector2i] = []
		for d in game._open_dirs(cell):
			if d == -dir:
				continue
			var next: Vector2i = cell + d
			if game.wires.get_cell_source_id(next) == -1:
				continue
			if game._kind(next) == "server":
				continue
			options.append(d)
		if options.is_empty():
			walker["active"] = false
			return
		var choice: Vector2i = dir if options.has(dir) else options.pick_random()
		walker["dir"] = choice
		walker["cell"] = cell + choice
		walker["from"] = game.wires.map_to_local(cell)
		walker["to"] = game.wires.map_to_local(cell + choice)

	var pos: Vector2 = (walker["from"] as Vector2).lerp(walker["to"], walker["t"])
	var history: PackedVector2Array = walker["history"]
	if history.is_empty() or history[history.size() - 1].distance_to(pos) >= TRAIL_GAP:
		history.append(pos)
		if history.size() > TRAIL:
			history.remove_at(0)
		walker["history"] = history


func _draw() -> void:
	# data pulses
	for walker in _walkers:
		if not walker["active"]:
			continue
		var history: PackedVector2Array = walker["history"]
		for i in history.size():
			var strength := float(i + 1) / history.size()
			var color := PULSE_COLOR
			color.a = strength * 0.9
			var square := 2.0 + strength
			draw_rect(Rect2(history[i] - Vector2(square, square) * 0.5, Vector2(square, square)), color)

	# server lamps
	var current_x: float = game._current_server.x
	var next_x := INF
	for server in game.servers:
		if server.x > current_x:
			next_x = minf(next_x, float(server.x))
	for server in game.servers:
		var state := "later"
		if server.x < current_x:
			state = "hacked"
		elif server.x == current_x:
			state = "here"
		elif float(server.x) == next_x:
			state = "next"
		var center: Vector2 = game._server_centers[server]
		for i in 3:
			var blink := 1.0
			if state == "next":
				blink = 1.0 if fmod(_time * 2.0 + i * 0.33, 1.0) < 0.5 else 0.25
			elif state == "later":
				blink = 0.35 + 0.35 * (sin(_time * 1.5 + i * 2.0 + center.x) * 0.5 + 0.5)
			elif state == "here":
				blink = 0.75 + 0.25 * sin(_time * 3.0 + i)
			var color: Color = LAMP_COLORS[state]
			color.a = blink
			var lamp := center + Vector2(-10.0 + i * 10.0, -88.0)
			draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), color)
