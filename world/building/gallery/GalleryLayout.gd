extends RefCounted
## Layout of the demo gallery, shared by the generator (build_gallery.gd) and the runtime
## level (GalleryLevel.gd): four halls side by side along +Z, joined by an entrance corridor
## at their west end (x < -2). In every hall, row A exhibits sit north of the red aisle and
## row B south of it; exhibit i of a row is centred at x = i * BAY + 5.

const BAY := 11.0
const HALL_PITCH := 26.0
## Bays per row in each hall: 1 build, 2 renderers, 3 UI, 4 teammates.
const HALL_BAYS := [6, 5, 3, 3]
const HALL_TITLES := ["第一部分 · 关卡搭建", "第二部分 · 渲染器", "第三部分 · 统一界面", "第四部分 · 指挥队友"]
const ROW_A_PLAQUE_Z := 8.4
const ROW_B_PLAQUE_Z := 12.6
## Visitor stops stand near the aisle centre, so the HUD does not lock onto the other row.
const ROW_A_VIEW_Z := 11.8
const ROW_B_VIEW_Z := 9.2
const AISLE_Z := 10.5
const SPAWN := Vector3(-7.5, 0, 10.5)

static func hall_z(hall: int) -> float:
	return float(hall) * HALL_PITCH

## Centre of exhibit `i` (0-based) in `row` (0 = A, 1 = B) of `hall` (0-based), at floor level.
static func centre(hall: int, row: int, i: int) -> Vector3:
	return Vector3(float(i) * BAY + 5.0, 0, hall_z(hall) + (3.5 if row == 0 else 17.5))

## World XZ rectangle of one exhibit bay plus the aisle in front of it (area-gated demos).
static func bay_area(hall: int, row: int, i: int) -> Rect2:
	var z0 := hall_z(hall) + (-2.5 if row == 0 else 8.1)
	return Rect2(float(i) * BAY - 0.5, z0, BAY, 15.4)
