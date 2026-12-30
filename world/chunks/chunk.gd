extends Node3D

const ROW_OFFSET := 8.0
const Planner = preload("route_planner.gd")
const Zone = preload("res://world/obstacles/perfect_jump_zone.gd")
const Profile = preload("course_profile.gd")
const COIN = preload("res://world/collectibles/coin.tscn")
const HAZARDS := [preload("res://world/obstacles/wall.tscn"),
		preload("res://world/obstacles/lane_hurdle.tscn"),
		preload("res://world/obstacles/lane_beam.tscn")]

signal collected(body: Node3D)
var row: Planner.Row
var roofs: Array[Node3D] = []
var hazards: Array[StaticBody3D] = []
var coins: Array[Area3D] = []


func prepare(profile: Profile) -> void:
	for scene in profile.rooftops:
		var roof := scene.instantiate() as Node3D
		add_child(roof)
		roofs.append(roof)
	# Two slots per type cover even a pair of identical obstacles.
	for scene: PackedScene in HAZARDS:
		for slot in 2:
			var obstacle := scene.instantiate() as StaticBody3D
			add_child(obstacle)
			hazards.append(obstacle)
	for index in 3:
		var coin := COIN.instantiate() as Area3D
		add_child(coin)
		coin.body_entered.connect(_pickup.bind(coin))
		coins.append(coin)


func populate(plan: Planner.Row) -> void:
	row = plan
	for index in roofs.size():
		roofs[index].visible = index == row.roof
	clear_row()
	var slot := 0
	for index in 3:
		var kind := row.hazards[index]
		if kind >= 0:
			var obstacle := hazards[2 * kind + slot]
			obstacle.position = Vector3((index - 1) * Profile.SPACING, 0, -ROW_OFFSET)
			if kind == 1:
				var zone := obstacle.get_node("PerfectJumpZone") as Zone
				zone.set_pace(row.speed / Zone.REFERENCE_SPEED)
			obstacle.collision_layer = 2
			obstacle.show()
			slot += 1
		var coin := coins[index]
		coin.position = Vector3(row.lane * Profile.SPACING, 0.8, 6.0 - ROW_OFFSET - 3 * index)
		coin.show()
		coin.get_node("Disc").show()
		coin.monitoring = true


func cull_passed_coins(runner_z: float) -> void:
	# Only hide the visual. Pickup and scoring still use the original Area3D.
	for coin in coins:
		if coin.visible and position.z + coin.position.z > runner_z - .6:
			coin.get_node("Disc").hide()


func clear_row() -> void:
	for obstacle in hazards:
		obstacle.hide()
		obstacle.collision_layer = 0


func _pickup(body: Node3D, coin: Area3D) -> void:
	if coin.visible:
		coin.hide()
		coin.set_deferred("monitoring", false)
		collected.emit(body)

