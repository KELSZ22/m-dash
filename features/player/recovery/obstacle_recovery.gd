## Obstacle metadata and its automatic recovery. Attach to an obstacle root as
## `metadata/recovery`. The inherited profile holds the collision penalty.
class_name ObstacleRecovery
extends "res://features/player/impact/impact_profile.gd"

enum Category { LOW_OVERHEAD, LOW_BARRIER, HIGH_WALL, SIDE_OBSTACLE, MINOR_OBSTACLE }
## BREAK is the original behaviour: release the obstacle and stagger through.
enum Path { BREAK, UNDER, OVER, REDIRECT }

@export var category: Category = Category.HIGH_WALL
## What the player should have done. Informational for tutorials and tools.
@export var intended_action: StringName = &"change_lane"
@export var path: Path = Path.REDIRECT
## Recovery clip after the impact sequence. Redirects append Left or Right.
@export var animation: StringName
## Clip used when no recovery path is available.
@export var blocked_animation: StringName = &"HitHeavy"
## Arcade impact reaction played before any recovery clip.
@export var impact_animation: StringName = &"HitHeavy"

@export_group("Impact sequence")
## Visible contact reaction before recoil.
@export_range(.06, .28) var impact_seconds: float = .12
## Backward travel away from the obstacle, in metres.
@export_range(.04, .5) var recoil_distance: float = .22
@export_range(.05, .22) var recoil_seconds: float = .10
## Brief hold after recoil so the mistake reads before recovery.
@export_range(.04, .2) var delay_seconds: float = .08
## Blend from reduced speed back to a full run after recovery.
@export_range(.1, .5) var accelerate_seconds: float = .22
@export_range(.02, .15) var blend_seconds: float = .06

@export_group("Virtual path")
## Brace, climb or push-off before travel resumes.
@export_range(.05, .5) var entry_seconds: float = .16
@export_range(.05, .5) var exit_seconds: float = .2
## Short reaction away from the contact, in metres per second.
@export_range(0.0, 6.0) var rebound_speed: float = 1.5
## Sideways travel time for a full lane.
@export_range(.2, .8) var lane_seconds: float = .38
## Temporary collision height while under or over the obstacle.
@export_range(.6, 1.8) var body_height: float = 1.0
## Abandon the path and release the obstacle after this long.
@export_range(.5, 3.0) var timeout_seconds: float = 1.8

@export_group("Clip marks")
## Clip time where the crossing pose begins and ends.
@export var cross_mark: float = .16
@export var exit_mark: float = .4


func recoil_speed() -> float:
	return recoil_distance / maxf(recoil_seconds, .04)
