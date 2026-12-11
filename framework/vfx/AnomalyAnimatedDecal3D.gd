@tool
class_name AnomalyAnimatedDecal3D
extends Decal
## Godot 4.8 animated Decal for 1-3 blackout chase warnings & rule-horror dynamic wall anomalies.
## Supports flipbook frame-stepping across a sprite sheet (via ImageTexture frame blitting or
## procedural ink-ring pulse fallback) plus animated emission_energy pulsing on alert.

@export var sprite_sheet: Texture2D
@export_range(1, 16) var hframes: int = 4
@export_range(1, 16) var vframes: int = 1
@export_range(1.0, 30.0, 0.5) var fps: float = 8.0
@export var anomaly_tint := Color(0.88, 0.16, 0.22, 0.92)
@export var alert_active: bool = true:
	set(v):
		alert_active = v
		_update_alert_visuals()

var _elapsed: float = 0.0
var _frame_idx: int = -1
var _frames: Array[ImageTexture] = []


func _ready() -> void:
	size = Vector3(1.8, 0.6, 1.8)
	modulate = anomaly_tint
	albedo_mix = 0.9
	emission_energy = 1.6 if alert_active else 0.15
	_rebuild_frames()
	_apply_frame(0)


func _process(delta: float) -> void:
	if _frames.is_empty():
		return
	_elapsed += delta
	var total := _frames.size()
	var next_idx := int(floor(_elapsed * maxf(fps, 0.5))) % total
	if next_idx != _frame_idx:
		_apply_frame(next_idx)
	if alert_active:
		emission_energy = 1.15 + 0.75 * (0.5 + 0.5 * sin(_elapsed * 6.0))


func _update_alert_visuals() -> void:
	emission_energy = 1.6 if alert_active else 0.15
	modulate = anomaly_tint if alert_active else anomaly_tint.darkened(0.55)


func _apply_frame(idx: int) -> void:
	if idx < 0 or idx >= _frames.size():
		return
	_frame_idx = idx
	texture_albedo = _frames[idx]
	texture_emission = _frames[idx]


func _rebuild_frames() -> void:
	_frames.clear()
	if sprite_sheet != null:
		var src := sprite_sheet.get_image()
		if src != null and not src.is_empty():
			var fw := maxi(1, src.get_width() / maxi(hframes, 1))
			var fh := maxi(1, src.get_height() / maxi(vframes, 1))
			for y in range(vframes):
				for x in range(hframes):
					var sub := src.get_region(Rect2i(x * fw, y * fh, fw, fh))
					_frames.append(ImageTexture.create_from_image(sub))
			return

	# Procedural fallback: 4-frame pulsing rule-horror ink sigil ring (works out of the box)
	var dim := 64
	for f in range(4):
		var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
		var phase := float(f) / 4.0
		var r_inner := 0.22 + 0.12 * phase
		var r_outer := r_inner + 0.10
		for py in range(dim):
			for px in range(dim):
				var uv := Vector2((float(px) + 0.5) / float(dim), (float(py) + 0.5) / float(dim)) * 2.0 - Vector2.ONE
				var d := uv.length()
				var ring := 1.0 - smoothstep(0.0, 0.06, absf(d - r_outer))
				var core := 1.0 - smoothstep(0.10, 0.24, d)
				var a := clampf(ring * 0.9 + core * (0.65 - 0.25 * phase), 0.0, 1.0)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
		_frames.append(ImageTexture.create_from_image(img))


func set_alert_state(active: bool) -> void:
	alert_active = active
