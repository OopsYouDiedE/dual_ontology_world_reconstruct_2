extends RefCounted
class_name Opening15mLayout
## Shared geometry facts of the multi-storey opening level: storey heights, the winding stair and
## every vision marker (id -> world position / probe size). The scene builder, the rule simulation
## and the playtest pilot all read this one table.

const H := 4.2
const HT := 9.6
const Y_UP := 4.8
const Y_DN := -4.8
const SPIRAL_CENTER := Vector2(6.8, -164.0)
const SPIRAL_HALF := 2.3
const SPIRAL_RISE := 0.8
const SPIRAL_FLIGHTS := 6
## Where the winding stair's second turn lets you out: the atrium gallery, west strip.
const SPIRAL_EXIT := Vector3(-18.5, Y_UP + 0.05, 15.0)

const MARKERS := {
	"hearth_302": {"pos": Vector3(0.0, 0.12, -166.0), "size": Vector3(6.4, 0.24, 6.4)},
	"notice_302": {"pos": Vector3(2.2, 1.55, -173.5), "size": Vector3(1.4, 1.0, 0.4)},
	"anchor_desk_302": {"pos": Vector3(-6.0, 1.35, -164.0), "size": Vector3(2.4, 1.2, 1.8)},
	"spiral_302_top": {"pos": Vector3(4.5, Y_UP + 0.9, -161.2), "size": Vector3(2.0, 2.0, 2.0)},
	"page_304": {"pos": Vector3(-3.0, 0.2, -184.0), "size": Vector3(1.8, 0.5, 1.8)},
	"lecture_304": {"pos": Vector3(4.5, 0.8, -189.0), "size": Vector3(1.2, 0.6, 1.2)},
	"lamp_304": {"pos": Vector3(0.0, 2.8, -183.0), "size": Vector3(2.6, 0.8, 2.6)},
	"pipe_304": {"pos": Vector3(6.2, 1.4, -183.0), "size": Vector3(1.4, 2.0, 1.4)},
	"hale_actor": {"pos": Vector3(3.0, 1.4, -182.0), "size": Vector3(1.2, 2.0, 1.2)},
	"lamp_nc_1": {"pos": Vector3(0.0, 2.8, -134.0), "size": Vector3(2.6, 0.8, 2.6)},
	"pipe_nc_1": {"pos": Vector3(3.6, 1.4, -138.0), "size": Vector3(1.2, 2.0, 1.8)},
	"thresh_alca": {"pos": Vector3(-4.6, 0.15, -119.0), "size": Vector3(1.4, 0.3, 3.4)},
	"hearth_alca": {"pos": Vector3(-9.5, 0.12, -119.0), "size": Vector3(5.0, 0.24, 5.0)},
	"lamp_nc_2": {"pos": Vector3(0.0, 2.8, -92.0), "size": Vector3(2.6, 0.8, 2.6)},
	"pipe_nc_2": {"pos": Vector3(-3.6, 1.4, -96.0), "size": Vector3(1.2, 2.0, 1.8)},
	"thresh_alcb": {"pos": Vector3(4.6, 0.15, -75.0), "size": Vector3(1.4, 0.3, 3.4)},
	"hearth_alcb": {"pos": Vector3(9.5, 0.12, -75.0), "size": Vector3(5.0, 0.24, 5.0)},
	"thresh_alcc": {"pos": Vector3(-4.6, 0.15, -31.0), "size": Vector3(1.4, 0.3, 3.4)},
	"hearth_alcc": {"pos": Vector3(-9.5, 0.12, -31.0), "size": Vector3(5.0, 0.24, 5.0)},
	"wallpaper_nc": {"pos": Vector3(-4.2, 1.55, -78.0), "size": Vector3(0.6, 2.0, 110.0)},
	"pendulum_bob": {"pos": Vector3(0.0, 3.0, 16.0), "size": Vector3(5.5, 1.2, 5.5)},
	"fixed_point_s03": {"pos": Vector3(0.0, 0.15, 16.0), "size": Vector3(3.4, 0.3, 3.4)},
	"hearth_atrium": {"pos": Vector3(0.0, 0.12, 8.0), "size": Vector3(5.6, 0.24, 5.6)},
	"gate_west_sign": {"pos": Vector3(-21.2, 3.4, 16.0), "size": Vector3(0.8, 0.9, 3.4)},
	"gate_east_sign": {"pos": Vector3(21.2, 3.4, 16.0), "size": Vector3(0.8, 0.9, 3.4)},
	"chime_indicator": {"pos": Vector3(0.0, 3.2, 29.0), "size": Vector3(6.0, 0.9, 1.2)},
	"lift_panel": {"pos": Vector3(0.0, 1.3, 35.9), "size": Vector3(2.4, 1.6, 0.8)},
	"boot_u02": {"pos": Vector3(-46.0, 0.35, 16.0), "size": Vector3(2.0, 0.6, 2.0)},
	"shoerack_u02": {"pos": Vector3(-27.0, 0.35, 10.5), "size": Vector3(2.2, 0.7, 2.2)},
	"sign_c03": {"pos": Vector3(-56.0, 2.7, 16.0), "size": Vector3(0.9, 0.9, 3.8)},
	"cart_c03": {"pos": Vector3(-51.0, 1.1, 12.0), "size": Vector3(2.2, 1.4, 2.2)},
	"hearth_dining": {"pos": Vector3(-92.0, 0.12, 22.0), "size": Vector3(5.6, 0.24, 5.6)},
	"hearth_cellar": {"pos": Vector3(-110.0, Y_DN + 0.12, 12.0), "size": Vector3(4.8, 0.24, 4.8)},
	"seal_1_dining": {"pos": Vector3(-122.0, Y_DN + 1.3, 16.0), "size": Vector3(2.4, 1.4, 2.4)},
	"hearth_archive": {"pos": Vector3(36.0, 0.12, 22.0), "size": Vector3(5.4, 0.24, 5.4)},
	"anchor_desk_arc": {"pos": Vector3(36.0, 1.3, 11.0), "size": Vector3(2.4, 1.2, 2.0)},
	"antimeme_code": {"pos": Vector3(58.0, 1.55, 5.4), "size": Vector3(2.2, 1.4, 1.4)},
	"antimeme_wall": {"pos": Vector3(76.0, 1.3, 4.4), "size": Vector3(1.6, 2.4, 3.6)},
	"telegraph_i02": {"pos": Vector3(106.0, Y_UP + 1.0, 8.5), "size": Vector3(2.4, 1.4, 2.0)},
	"seal_2_archive": {"pos": Vector3(121.0, Y_UP + 1.3, 16.0), "size": Vector3(2.4, 1.4, 2.4)},
	"stranger_w1": {"pos": Vector3(-34.0, 1.4, 50.0), "size": Vector3(2.2, 2.2, 2.2)},
	"stranger_w2": {"pos": Vector3(-26.0, 1.4, 70.0), "size": Vector3(2.2, 2.2, 2.2)},
	"stranger_e1": {"pos": Vector3(34.0, 1.4, 50.0), "size": Vector3(2.2, 2.2, 2.2)},
	"stranger_e2": {"pos": Vector3(26.0, 1.4, 70.0), "size": Vector3(2.2, 2.2, 2.2)},
	"lamp_wait_w": {"pos": Vector3(-42.0, 2.8, 60.0), "size": Vector3(2.6, 0.8, 2.6)},
	"pipe_wait_w": {"pos": Vector3(-68.0, 1.4, 60.0), "size": Vector3(1.4, 2.0, 1.8)},
	"hearth_wait_w": {"pos": Vector3(-52.0, 0.12, 58.0), "size": Vector3(5.6, 0.24, 5.6)},
	"tally_station": {"pos": Vector3(-58.0, 1.3, 76.0), "size": Vector3(2.4, 1.4, 2.4)},
	"catwalk_rail": {"pos": Vector3(0.0, Y_UP + 0.6, 60.0), "size": Vector3(3.0, 2.0, 3.0)},
	"tally_upper": {"pos": Vector3(10.0, Y_UP + 1.3, 92.0), "size": Vector3(2.4, 1.4, 2.4)},
	"hearth_desk": {"pos": Vector3(-12.0, 0.12, 102.0), "size": Vector3(5.6, 0.24, 5.6)},
	"checkout_bell": {"pos": Vector3(9.0, 1.45, 107.0), "size": Vector3(2.8, 1.4, 2.2)},
	"east_candlestick": {"pos": Vector3(18.0, 1.4, 100.0), "size": Vector3(1.8, 1.4, 1.8)},
	"causal_scale": {"pos": Vector3(14.0, 1.35, 107.0), "size": Vector3(2.4, 1.4, 2.2)},
	"catalog_ledger": {"pos": Vector3(-9.0, 1.35, 107.0), "size": Vector3(2.4, 1.4, 2.2)},
	"chime_desk": {"pos": Vector3(0.0, 3.2, 112.0), "size": Vector3(5.0, 0.9, 1.2)},
	"passenger_ledger": {"pos": Vector3(-8.0, 1.35, 126.0), "size": Vector3(2.2, 1.4, 2.0)},
	"gate_exit_sign": {"pos": Vector3(0.0, 2.7, 134.0), "size": Vector3(4.2, 1.0, 1.2)},
	"exit_threshold": {"pos": Vector3(0.0, 0.2, 148.0), "size": Vector3(8.0, 0.4, 2.4)},
}
