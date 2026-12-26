extends Resource

@export_range(.0, 1.0) var severity: float = 1.0
@export_range(.1, 1.0) var speed_multiplier: float = .5
@export_range(.06, .6) var hit_seconds: float = .16
@export_range(.08, 1.0) var recovery_seconds: float = .24


func speed_at(progress: float, curve: Curve) -> float:
	var weight := smoothstep(0, 1, progress)
	if curve and curve.point_count >= 2:
		weight = clampf(curve.sample_baked(progress), 0.0, 1.0)
	return lerpf(speed_multiplier, 1.0, weight)
