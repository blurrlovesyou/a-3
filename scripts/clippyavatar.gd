extends Control
# clippy's face (isla's animations) 
# the dialogue tags like {thinking} call set_expression("thinking"). tags without an animation use the aliases below, and anything unknown falls back to 'idle'.
# animations come from two sprite sheets (frames side by side in one png). more expressions later:
# make another sheet, add it to 'extra_sheets' and use its name in a {tag}.

@export var idle_sheet: Texture2D                 # empty = scenes/clippy (idle sprite sheet).png
@export var thinking_sheet: Texture2D             # empty = scenes/clippy (thinking sprite sheet).png
@export var frame_count := 4                      # frames in each sheet
@export var fps := 8.0
@export var remove_white_background := true       # the sheets have a solid white background: make it see-through (the white of the eyes stays)
@export var hold_first_frame := 14.0              # the first frame stays this much longer (1 = same as the others), so he blinks now and then
@export var extra_sheets := {}                    # name -> sheet, for more expressions, eg. {"happy": preload(...)}
@export var expression_aliases := {"happy": "idle", "confused": "thinking", "suspicious": "thinking", "angry": "thinking"}
@export var frames: SpriteFrames                  # a ready made SpriteFrames instead of the sheets 
@export var idle_animation := "idle"
@export var sprite_scale := 1.0
@export var face_size := Vector2(72, 72)
@export var backdrop_color := Color(0.09, 0.1, 0.13)

var expression := "idle"
var _sprite: AnimatedSprite2D


func _ready() -> void:
	custom_minimum_size = face_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frames == null:
		frames = _frames_from_sheets()
	if frames != null:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = frames
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * sprite_scale
		_sprite.position = face_size / 2.0
		add_child(_sprite)
		_play(idle_animation)


func set_expression(name: String) -> void:
	expression = name.strip_edges().to_lower()
	if expression == "":
		expression = "idle"
	if _sprite != null:
		var wanted: String = expression_aliases.get(expression, expression)
		if frames.has_animation(wanted):
			_play(wanted)
		else:
			_play(idle_animation)
	queue_redraw()


func _play(animation: String) -> void:
	if _sprite != null and frames.has_animation(animation) and _sprite.animation != animation:
		_sprite.play(animation)
	elif _sprite != null and not _sprite.is_playing():
		_sprite.play(animation)


func _frames_from_sheets() -> SpriteFrames:
	var sheets := {}
	var idle: Texture2D = idle_sheet
	if idle == null and ResourceLoader.exists("res://scenes/clippy (idle sprite sheet).png"):
		idle = load("res://scenes/clippy (idle sprite sheet).png")
	var thinking: Texture2D = thinking_sheet
	if thinking == null and ResourceLoader.exists("res://scenes/clippy (thinking sprite sheet).png"):
		thinking = load("res://scenes/clippy (thinking sprite sheet).png")
	if idle != null:
		sheets["idle"] = idle
	if thinking != null:
		sheets["thinking"] = thinking
	for key in extra_sheets:
		sheets[str(key)] = extra_sheets[key]
	if not sheets.has("idle"):
		return null                                   # no art found: the placeholder drawing is used

	var result := SpriteFrames.new()
	result.remove_animation("default")
	for key in sheets:
		var sheet: Texture2D = sheets[key]
		result.add_animation(key)
		result.set_animation_loop(key, true)
		result.set_animation_speed(key, fps)
		if remove_white_background:
			sheet = _without_white_background(sheet)
		var frame_width := sheet.get_width() / frame_count
		for i in frame_count:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(i * frame_width, 0, frame_width, sheet.get_height())
			result.add_frame(key, atlas, hold_first_frame if i == 0 else 1.0)
	return result


# makes the white that touches the edge of each frame transparent (flood fill from the edges)
func _without_white_background(sheet: Texture2D) -> Texture2D:
	var img := sheet.get_image()
	if img == null:
		return sheet
	img.convert(Image.FORMAT_RGBA8)
	var frame_width := img.get_width() / frame_count
	var height := img.get_height()
	for f in frame_count:
		var x0 := f * frame_width
		var stack: Array[Vector2i] = []
		for x in frame_width:
			stack.append(Vector2i(x0 + x, 0))
			stack.append(Vector2i(x0 + x, height - 1))
		for y in height:
			stack.append(Vector2i(x0, y))
			stack.append(Vector2i(x0 + frame_width - 1, y))
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			if p.x < x0 or p.x >= x0 + frame_width or p.y < 0 or p.y >= height:
				continue
			var color := img.get_pixelv(p)
			if color.a < 0.5 or color.r < 0.99 or color.g < 0.99 or color.b < 0.99:
				continue
			img.set_pixelv(p, Color(0, 0, 0, 0))
			stack.append(p + Vector2i(1, 0))
			stack.append(p + Vector2i(-1, 0))
			stack.append(p + Vector2i(0, 1))
			stack.append(p + Vector2i(0, -1))
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, face_size), backdrop_color)
	draw_rect(Rect2(Vector2.ZERO, face_size), Color(0.35, 0.38, 0.4), false, 1.0)
	if _sprite != null:
		return
	# placeholder paperclip, only used when there is no art
	var wire := Color(0.78, 0.8, 0.84)
	if expression == "angry":
		wire = Color(0.95, 0.45, 0.45)
	var w := 3.0
	var cx := face_size.x / 2.0
	draw_arc(Vector2(cx, 22), 17, PI, TAU, 20, wire, w)
	draw_line(Vector2(cx - 17, 22), Vector2(cx - 17, 52), wire, w)
	draw_line(Vector2(cx + 17, 22), Vector2(cx + 17, 52), wire, w)
	draw_arc(Vector2(cx, 52), 17, 0.0, PI, 20, wire, w)
	draw_arc(Vector2(cx, 28), 8, PI, TAU, 14, wire, w)
	draw_line(Vector2(cx - 8, 28), Vector2(cx - 8, 46), wire, w)
	draw_line(Vector2(cx + 8, 28), Vector2(cx + 8, 60), wire, w)
	var eye_y := 24.0
	for ex in [cx - 6.0, cx + 6.0]:
		draw_circle(Vector2(ex, eye_y), 4.5, Color.WHITE)
		draw_circle(Vector2(ex + 1.0, eye_y + 0.5), 1.8, Color(0.05, 0.05, 0.1))
