extends RefCounted
class_name Opening15mRooms
## Room registry of the multi-storey opening level: footprint (x, z, w, d), storey band
## (y_min inclusive, y_max exclusive) and the 1900 rules active there (<= 3 per room).
## The geometry itself is authored in opening_15m_structure.tscn (see build_opening_15m.gd).

const GROUND := [-0.6, 4.3]
const UPPER := [4.3, 10.0]
const LOWER := [-6.0, -2.4]

## Order matters: the first match wins (lift closet before the concourse, upper/lower bands
## before the ground rooms that share their footprint).
const ROOM_SPECS := {
	"freight_lift": {"title": "Freight lift closet", "rect": Rect2(-3.0, 32.0, 6.0, 5.0), "y": GROUND, "rules": ["S-05", "B-01"]},
	"service_tunnel": {"title": "Service tunnel & lift pit", "rect": Rect2(-3.0, 32.0, 6.0, 62.0), "y": LOWER, "rules": ["S-05", "P-02"]},
	"dining_cellar": {"title": "Dining cellar", "rect": Rect2(-130.0, 6.0, 32.0, 20.0), "y": LOWER, "rules": ["U-02", "P-02"]},
	"atrium_gallery": {"title": "Atrium gallery", "rect": Rect2(-22.0, 0.0, 44.0, 32.0), "y": UPPER, "rules": ["T-01", "S-03"]},
	"catwalk": {"title": "Concourse catwalk", "rect": Rect2(-3.0, 32.0, 6.0, 56.0), "y": UPPER, "rules": ["S-03", "T-02"]},
	"clock_mezzanine": {"title": "Clock hall mezzanine", "rect": Rect2(-22.0, 88.0, 44.0, 10.0), "y": UPPER, "rules": ["T-02", "C-01"]},
	"archive_loft": {"title": "Archive loft", "rect": Rect2(92.0, 4.0, 38.0, 24.0), "y": UPPER, "rules": ["I-02", "I-05"]},
	"room_302": {"title": "Room 302 with winding stair", "rect": Rect2(-10.0, -174.0, 20.0, 18.0), "y": [-0.6, 10.0], "rules": ["P-02", "S-02", "S-06"]},
	"room_304": {"title": "Room 304 (charred)", "rect": Rect2(-10.0, -192.0, 20.0, 18.0), "y": GROUND, "rules": ["P-04", "S-02"]},
	"north_corridor": {"title": "North corridor", "rect": Rect2(-4.5, -156.0, 9.0, 156.0), "y": GROUND, "rules": ["S-01", "P-02", "P-04"]},
	"alcove_a": {"title": "Alcove A", "rect": Rect2(-15.0, -124.0, 10.5, 10.0), "y": GROUND, "rules": ["S-01", "P-02"]},
	"alcove_b": {"title": "Alcove B", "rect": Rect2(4.5, -80.0, 10.5, 10.0), "y": GROUND, "rules": ["S-01", "P-02"]},
	"alcove_c": {"title": "Alcove C", "rect": Rect2(-15.0, -36.0, 10.5, 10.0), "y": GROUND, "rules": ["S-01", "P-02"]},
	"pendulum_atrium": {"title": "Foucault atrium", "rect": Rect2(-22.0, 0.0, 44.0, 32.0), "y": GROUND, "rules": ["T-01", "T-02", "S-03"]},
	"dining_salon": {"title": "Dining salon", "rect": Rect2(-130.0, 4.0, 108.0, 24.0), "y": GROUND, "rules": ["U-02", "C-03", "P-02"]},
	"archive_vault": {"title": "Archive vault", "rect": Rect2(22.0, 4.0, 108.0, 24.0), "y": GROUND, "rules": ["S-02", "I-05", "I-02"]},
	"waiting_concourse": {"title": "Waiting concourse", "rect": Rect2(-72.0, 32.0, 144.0, 56.0), "y": GROUND, "rules": ["I-04", "D-03", "P-04"]},
	"clocktower_desk": {"title": "Clock hall", "rect": Rect2(-22.0, 88.0, 44.0, 30.0), "y": GROUND, "rules": ["C-01", "T-02", "C-05"]},
	"platform_exit": {"title": "Platform gate", "rect": Rect2(-16.0, 118.0, 32.0, 36.0), "y": GROUND, "rules": ["T-01", "C-01"]},
}

static func room_at(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	for rid in ROOM_SPECS:
		var spec: Dictionary = ROOM_SPECS[rid]
		var band: Array = spec["y"]
		if pos.y >= float(band[0]) and pos.y < float(band[1]) and (spec["rect"] as Rect2).has_point(p):
			return rid
	return "corridor_edge"
