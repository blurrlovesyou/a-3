extends Node2D

signal stage_cleared
signal stage_failed

@export var stage_name: String = "STAGE 2"
@export var edge_padding: float = 1.0
@export var sample_distance: float = 2.0
@export var success_label: CanvasItem
@export var info_label: CanvasItem
@export var success_animation: AnimationPlayer
@export var success_animation_name: StringName = &"pop"

const MIN_OUTSIDE_AREA: float = 0.01

@onready var slider: Area2D = $Slider
@onready var slider_shape: CollisionShape2D = $Slider/CollisionShape2D
@onready var end_zone: Area2D = $EndZone
@onready var end_shape: CollisionShape2D = $EndZone/CollisionShape2D
@onready var safe_zone: Area2D = $SafeZone

var completed: bool = false
var _slider_outline: PackedVector2Array = PackedVector2Array()
var _safe_polygons: Array[PackedVector2Array] = []
var _end_polygon: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	_slider_outline = _build_slider_outline()
	_safe_polygons = _collect_safe_polygons()
	_end_polygon = _build_end_polygon()

	if not slider.slider_moved.is_connected(_on_slider_moved):
		slider.slider_moved.connect(_on_slider_moved)
	if not slider.released_early.is_connected(_on_slider_released_early):
		slider.released_early.connect(_on_slider_released_early)
	if not end_zone.area_entered.is_connected(_on_end_zone_area_entered):
		end_zone.area_entered.connect(_on_end_zone_area_entered)

	_hide_success()

	if not is_slider_inside_safe_zone(slider.global_position):
		push_warning("%s: Slider start position is not fully inside SafeZone." % stage_name)


func _build_slider_outline() -> PackedVector2Array:
	var shape: Shape2D = slider_shape.shape
	var points := PackedVector2Array()

	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size / 2.0
		points = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		])
	elif shape is CircleShape2D:
		var radius: float = (shape as CircleShape2D).radius
		for i in range(16):
			points.append(Vector2.from_angle(TAU * float(i) / 16.0) * radius)
	elif shape != null:
		push_warning("%s: Slider shape should be RectangleShape2D or CircleShape2D. Using its bounding rect." % stage_name)
		var rect: Rect2 = shape.get_rect()
		points = PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
	else:
		push_error("%s: Slider/CollisionShape2D has no shape." % stage_name)

	return slider_shape.transform * points


func _build_end_polygon() -> PackedVector2Array:
	if end_shape == null or end_shape.shape == null:
		push_error("%s: EndZone/CollisionShape2D has no shape." % stage_name)
		return PackedVector2Array()
	var rect: Rect2 = end_shape.shape.get_rect()
	var points := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	return end_shape.transform * points


func is_slider_touching_end_zone(center_global: Vector2) -> bool:
	if _end_polygon.size() < 3 or _slider_outline.size() < 3:
		return false
	var slider_xform: Transform2D = slider.global_transform
	slider_xform.origin = center_global
	var to_end_local: Transform2D = end_zone.global_transform.affine_inverse() * slider_xform
	var outline: PackedVector2Array = to_end_local * _slider_outline
	return not Geometry2D.intersect_polygons(outline, _end_polygon).is_empty()


func _collect_safe_polygons() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []

	for child in safe_zone.get_children():
		if child is CollisionPolygon2D:
			var poly_node := child as CollisionPolygon2D
			if not poly_node.disabled and poly_node.polygon.size() >= 3:
				result.append(poly_node.transform * poly_node.polygon)
		elif child is CollisionShape2D:
			var shape_node := child as CollisionShape2D
			if not shape_node.disabled and shape_node.shape is RectangleShape2D:
				var half: Vector2 = (shape_node.shape as RectangleShape2D).size / 2.0
				var rect_points := PackedVector2Array([
					Vector2(-half.x, -half.y),
					Vector2(half.x, -half.y),
					Vector2(half.x, half.y),
					Vector2(-half.x, half.y),
				])
				result.append(shape_node.transform * rect_points)

	if result.is_empty():
		push_error("%s: SafeZone has no usable CollisionPolygon2D." % stage_name)

	return result


func is_slider_inside_safe_zone(center_global: Vector2) -> bool:
	if _safe_polygons.is_empty() or _slider_outline.size() < 3:
		return false

	var slider_xform: Transform2D = slider.global_transform
	slider_xform.origin = center_global
	var to_safe_local: Transform2D = safe_zone.global_transform.affine_inverse() * slider_xform

	var outline: PackedVector2Array = to_safe_local * _slider_outline
	if edge_padding > 0.0:
		var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(
			outline, edge_padding, Geometry2D.JOIN_MITER
		)
		if not grown.is_empty():
			outline = grown[0]

	var outside: Array[PackedVector2Array] = [outline]
	for safe_poly in _safe_polygons:
		var remaining: Array[PackedVector2Array] = []
		for piece in outside:
			remaining.append_array(Geometry2D.clip_polygons(piece, safe_poly))
		outside = remaining
		if outside.is_empty():
			return true

	for piece in outside:
		if absf(_polygon_area(piece)) > MIN_OUTSIDE_AREA:
			return false
	return true


func _polygon_area(points: PackedVector2Array) -> float:
	var area: float = 0.0
	var count: int = points.size()
	for i in range(count):
		area += points[i].cross(points[(i + 1) % count])
	return area * 0.5


func _on_slider_moved(from_pos: Vector2, to_pos: Vector2) -> void:
	if completed or not is_visible_in_tree():
		return

	var distance: float = from_pos.distance_to(to_pos)
	var steps: int = maxi(1, ceili(distance / maxf(sample_distance, 0.5)))

	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var center: Vector2 = from_pos.lerp(to_pos, t)
		if not is_slider_inside_safe_zone(center):
			_fail_stage("touched boundary")
			return
		if is_slider_touching_end_zone(center):
			_clear_stage()
			return


func _on_end_zone_area_entered(area: Area2D) -> void:
	if completed or area != slider or not is_visible_in_tree():
		return

	if not is_slider_inside_safe_zone(slider.global_position):
		_fail_stage("touched boundary")
		return

	_clear_stage()


func _clear_stage() -> void:
	if completed:
		return
	completed = true
	slider.lock_slider()
	_show_success()
	print("%s: CLEARED" % stage_name)
	stage_cleared.emit()


func _on_slider_released_early() -> void:
	if completed or not is_visible_in_tree():
		return
	_fail_stage("released mouse")


func _fail_stage(reason: String) -> void:
	if completed:
		return

	completed = true
	slider.lock_slider()
	_set_info_visible(false)
	print("%s: FAILED (%s)" % [stage_name, reason])
	stage_failed.emit()


func reset_stage() -> void:
	completed = false
	slider.reset_slider()
	_hide_success()
	_set_info_visible(true)


func lock_stage() -> void:
	completed = true
	slider.lock_slider()


func set_input_suspended(suspended: bool) -> void:
	slider.set_input_suspended(suspended)


func _show_success() -> void:
	_set_info_visible(false)
	if success_label != null:
		success_label.show()
	if success_animation != null and success_animation.has_animation(success_animation_name):
		success_animation.stop()
		success_animation.play(success_animation_name)
		success_animation.advance(0.0)


func _hide_success() -> void:
	if success_animation != null:
		success_animation.stop()
	if success_label != null:
		success_label.hide()


func _set_info_visible(value: bool) -> void:
	if info_label != null:
		info_label.visible = value
