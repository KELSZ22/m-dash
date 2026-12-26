extends Resource

@export_range(1.0, 200.0) var recovery_distance: float = 100.0
@export var dash_recovery_enabled: bool = true
@export var distance_recovery_enabled: bool = true
@export_range(.5, 2.0) var warning_distance: float = 1.1
@export_range(.0, 1.5) var camera_warning_height_offset: float = .55
@export_range(.0, 3.0) var camera_warning_distance_offset: float = 1.6
@export_range(.0, 12.0) var camera_warning_fov_offset: float = 4.0
@export_range(.12, 1.5) var camera_transition_duration: float = .45
@export_range(.05, 1.0) var collision_event_cooldown: float = .32
@export_range(.12, 1.2) var reveal_seconds: float = .38
@export_range(.12, 1.2) var retreat_seconds: float = .42
