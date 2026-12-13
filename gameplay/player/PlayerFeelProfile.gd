extends Resource
## SI units. All ramps use elapsed time, independent of rendering frequency.
@export_range(0.4, 4.0, 0.05, "suffix:m/s") var walk_speed := 1.85
@export_range(1.0, 8.0, 0.05, "suffix:m/s") var sprint_speed := 3.4
@export_range(0.04, 0.45, 0.005, "suffix:s") var acceleration_time := 0.12
@export_range(0.04, 0.45, 0.005, "suffix:s") var braking_time := 0.105
@export_range(0.5, 2.5, 0.05) var reverse_gain := 1.45
@export_range(0.0, 1.0, 0.01) var air_control := 0.2
@export_range(0.2, 1.0, 0.01) var crouch_multiplier := 0.62
@export_range(90, 900, 10, "suffix:°/s") var turn_rate := 480.0
