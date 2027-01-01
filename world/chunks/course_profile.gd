class_name CourseProfile
extends Resource

const LENGTH := 20.0
const SPACING := 2.5
const FIRST_ROW := 16.0
## Narrow joint between neighboring roofs, smaller than either standing box.
@export_range(0, .30) var roof_joint := 0.0
## Paired narrow/wide choices leave the occupied corridor unchanged.
@export var roof_widths := PackedFloat32Array()
@export var rooftops: Array[PackedScene]


func valid_footprints() -> bool:
	if not (roof_joint >= 0 and roof_joint <= .30) or roof_widths.size() % 2:
		return false
	for width in roof_widths:
		if not is_finite(width) or width < 8.0 or width > 11.0:
			return false
	return true
