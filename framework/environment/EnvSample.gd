extends RefCounted
class_name EnvSample
## One environment sample at a world point: every measurable channel driving the 1900 world-OS
## rules (docs/design/1900-rule-horror-design-bible.md). Instruments never decide
## anything themselves: they read this and react physically.

const G_STANDARD := 9.80665

## Field potential (enrichment) and its spatial gradient.
var phi := 0.0
var grad_phi := Vector3.ZERO
## Real air flow through open doors / windows (m/s).
var wind := Vector3.ZERO
## Local humidity (0..1) and temperature (°C): decide whether a visible floor mist condenses.
var humidity := 0.6
var temperature := 12.0
## Upper edge of the heavy floor layer above the local floor (m).
var tide_height := 0.0
## Harmless sea fog density (0..1): a decoy only a lantern can tell apart.
var sea_fog := 0.0
## Effective gravity vector (m/s²): magnitude drives pendulum periods, horizontal part the off-centre swing.
var g_eff := Vector3(0, -G_STANDARD, 0)
## Local time rate relative to the main clock tower (1 = in step, 0 = stopped).
var time_rate := 1.0
## Optical lag of glass and mirror images (s).
var glass_lag := 0.0
## Optional rim colour shift strength of fast-moving edges (visual only, never a rule input).
var metric_doppler := 0.0
## Approach of the outer boundary (0..1), the sound currently pushing through, and its wind-up.
var boundary_pressure := 0.0
var exterior_sound := ""
var boundary_telegraph := false
## Projected presence of the unseen custodian and its undispersed wake (0..1).
var presence := 0.0
var wake := 0.0
## Room (floor zone room_id) the point lies in, "" when outside every room.
var room_id := ""
## True on the anchored skeleton (numbered passages, bearing walls, fixed hubs).
var anchored := true
## True when the point's room has every door and window shut (axiom II "no draught" in practice:
## |wind| below the breeze threshold).
var draught_free := true

func g_magnitude() -> float:
	return g_eff.length()

## Horizontal part of g_eff: the swing's off-centre pull.
func g_horizontal() -> Vector2:
	return Vector2(g_eff.x, g_eff.z)

## Period of a simple pendulum of `length` metres under this sample's gravity.
func pendulum_period(length: float) -> float:
	return TAU * sqrt(length / maxf(0.01, g_magnitude()))

func to_dict() -> Dictionary:
	return {
		"phi": snappedf(phi, 0.001), "grad_phi": grad_phi, "wind": wind,
		"humidity": snappedf(humidity, 0.01), "temperature": snappedf(temperature, 0.1),
		"tide_height": snappedf(tide_height, 0.01), "sea_fog": snappedf(sea_fog, 0.01),
		"g_eff": g_eff, "time_rate": snappedf(time_rate, 0.001), "glass_lag": snappedf(glass_lag, 0.01),
		"metric_doppler": snappedf(metric_doppler, 0.01),
		"boundary_pressure": snappedf(boundary_pressure, 0.01), "exterior_sound": exterior_sound,
		"boundary_telegraph": boundary_telegraph,
		"presence": snappedf(presence, 0.01), "wake": snappedf(wake, 0.01),
		"room_id": room_id, "anchored": anchored, "draught_free": draught_free,
	}

## Channel names the editor overlay can paint (scalar view of each).
const CHANNELS := ["phi", "grad_phi", "wind", "tide_height", "humidity", "g_eff", "time_rate",
	"glass_lag", "boundary_pressure", "presence", "wake"]

func scalar(channel: String) -> float:
	match channel:
		"grad_phi": return grad_phi.length()
		"wind": return wind.length()
		"g_eff": return g_magnitude()
		_:
			var v = get(channel)
			return float(v) if v is float or v is int else 0.0
