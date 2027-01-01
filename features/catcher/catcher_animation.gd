extends AnimationTree

const Motion = preload("catcher_motion.gd")
const CLIPS := [&"Climb", &"PressureSprint", &"JumpRise", &"JumpApex", &"RoofFlight",
	&"SlideEnter", &"SlideSustain", &"SlideExit", &"LandNormal", &"Recovery", &"Tag",
	&"HitBrace", &"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
var playback: AnimationNodeStateMachinePlayback
var _current: StringName = &"PressureSprint"
var _library: AnimationLibrary


func setup(animator: AnimationPlayer, library: AnimationLibrary) -> void:
	_library = library
	animator.stop()
	animator.add_animation_library(&"chase", library)
	anim_player = get_path_to(animator)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var machine := AnimationNodeStateMachine.new()
	for name in CLIPS:
		var node := AnimationNodeAnimation.new()
		node.animation = "chase/" + name
		machine.add_node(name, node)
	for source in CLIPS:
		for target in CLIPS:
			if source != target:
				var blend := AnimationNodeStateMachineTransition.new()
				blend.xfade_time = .065
				machine.add_transition(source, target, blend)
	tree_root = machine
	playback = get("parameters/playback")
	active = true
	playback.start(_current)
	advance(.17)


func animate(motion: Motion, delta: float) -> void:
	if _current != motion.clip:
		_current = motion.clip
		playback.travel(_current)
	var rate := 1.0
	var length := _library.get_animation(_current).length
	var cfg := motion.config
	match _current:
		&"PressureSprint":
			rate = length * clampf(motion.speed / cfg.stride_metres, .85, cfg.cadence_limit)
		&"LandNormal": rate = length / cfg.landing_seconds
		&"HitBrace": rate = length / cfg.impact_seconds
		&"Tag": rate = length / cfg.tag_seconds
		&"Recovery", &"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight":
			rate = length / cfg.penalty_seconds
		&"JumpRise":
			var span := motion.flight_length if motion.state == Motion.State.BUILDING_TRANSITION else cfg.obstacle_span * 2.0
			rate = length * motion.speed / (span * Motion.LAUNCH_FRACTION)
		&"RoofFlight": rate = length * motion.speed / (motion.flight_length * (1.0 - Motion.LAUNCH_FRACTION))
		&"JumpApex": rate = length * motion.speed / (cfg.obstacle_span * 2.0 * (1.0 - Motion.LAUNCH_FRACTION))
		&"SlideEnter", &"SlideExit": rate = length * motion.speed / (cfg.obstacle_span * .55)
	advance(delta * rate)
