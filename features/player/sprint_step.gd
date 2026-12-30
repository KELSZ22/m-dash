## Shared by the clip bake and the high-speed contact solver. Coordinates
## are forward metres, ankle height and heel pitch in degrees.
extends RefCounted

const STRIDE := 4.8
const WIDTH := .061
const SUPPORT := .125
const KEYS := [
	Vector4(0, .351, .1109, 0), Vector4(4, -.249, .1109, 0),
	Vector4(6, -.515, .238, 37), Vector4(8, -.633, .343, 62),
	Vector4(11, -.694, .454, 85), Vector4(13, -.688, .502, 93),
	Vector4(16, -.566, .609, 99), Vector4(19, -.377, .684, 89),
	Vector4(21, -.215, .681, 76), Vector4(23, -.016, .633, 55),
	Vector4(25, .194, .598, 32), Vector4(28, .463, .477, 8),
	Vector4(29.5, .533, .317, -4), Vector4(31, .476, .190, -5),
	Vector4(32, .351, .1109, 0)]


# The control points are immutable. Compute their tangents once for
# both the bake and the per-foot contact corrections.
static var _tangents := PackedVector3Array()


static func _static_init() -> void:
	for i in KEYS.size():
		_tangents.append(_slope(i))


static func _slope(i: int) -> Vector3:
	if i <= 1 or i == KEYS.size() - 1:
		return Vector3(-STRIDE / 32.0, 0, 0)
	var a: Vector4 = KEYS[i - 1]
	var b: Vector4 = KEYS[i]
	var c: Vector4 = KEYS[i + 1]
	var left := (b - a) / (b.x - a.x)
	var right := (c - b) / (c.x - b.x)
	var slope := Vector3.ZERO
	for axis in 3:
		var l := left[axis + 1]
		var r := right[axis + 1]
		if l * r > 0.0:
			slope[axis] = 2.0 * l * r / (l + r)
	return slope


static func sample(phase: float, effort: float) -> Vector3:
	var t := fposmod(phase, 1.0) * 32.0
	var i := 0
	while KEYS[i + 1].x < t:
		i += 1
	var a: Vector4 = KEYS[i]
	var b: Vector4 = KEYS[i + 1]
	var span := b.x - a.x
	var u := (t - a.x) / span
	var point := a.lerp(b, smoothstep(0.0, 1.0, u))
	var ankle := Vector3(point.y, point.z, point.w)
	ankle += span * u * (1.0 - u) * ((1.0 - u) * _tangents[i] - u * _tangents[i + 1])
	# Pick up the heel early, then open the knee before the foot passes the hip.
	ankle.y += effort * (.023 * smoothstep(11, 16, t) * (1.0 - smoothstep(18, 22, t))
		+ .022 * smoothstep(23, 27, t) * (1.0 - smoothstep(28, 31, t)))
	return ankle


## Compress the time spent on the ground around mid-support. Hermite
## shoulders match travel velocity at contact and the clip rate in flight.
static func contact_phase(phase: float, ratio: float) -> float:
	var middle := SUPPORT * .5
	var x := wrapf(phase - middle, -.5, .5)
	var half_contact := middle / ratio
	var distance := absf(x)
	if distance <= half_contact:
		return middle + x * ratio
	const RELEASE := .285
	if distance >= RELEASE:
		return phase
	var span := RELEASE - half_contact
	var u := (distance - half_contact) / span
	var offset := (middle - half_contact) * (1.0 - smoothstep(0.0, 1.0, u))
	offset += (ratio - 1.0) * span * u * (1.0 - u) * (1.0 - u) / (1.0 + 5.0 * u)
	return fposmod(phase + signf(x) * offset, 1.0)


## Shape flight only. Preserve the same linear sole travel in every clip
## so a change of effort cannot shift a planted foot during a crossfade.
static func power_step(phase: float, effort: float) -> Vector3:
	var ankle := sample(phase, effort)
	var t := fposmod(phase, 1.0)
	if t <= .17:
		return ankle
	var push := smoothstep(.17, .34, t) * (1.0 - smoothstep(.42, .61, t))
	var reach := smoothstep(.69, .88, t) * (1.0 - smoothstep(.90, .99, t))
	var fold := smoothstep(.39, .60, t) * (1.0 - smoothstep(.67, .84, t))
	# Start opening the knee before the heel passes underneath the hip.
	var unfold := smoothstep(.56, .68, t) * (1.0 - smoothstep(.70, .79, t))
	var extension := .022 + .018 * effort + .047 * maxf(0, effort - 1.0)
	ankle.x += extension * (.72 * reach - push)
	ankle.y += extension * (.63 * push + .35 * reach) + .026 * fold - .036 * unfold
	ankle.z += (3.0 + 3.5 * effort) * push
	return ankle
