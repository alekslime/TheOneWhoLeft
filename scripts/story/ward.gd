class_name Ward
extends Node
# Something that decides whether a blow lands on the enemy it is put on (stitched.gd, twin.gd). Every
# enemy's take_damage() asks stops() first.


static func on(enemy: Object) -> Ward:
	return enemy.get_meta(&"ward") if enemy.has_meta(&"ward") else null


static func stops(enemy: Object) -> bool:
	var w := on(enemy)
	return w != null and w.turned_aside()


func _enter_tree() -> void:
	get_parent().set_meta(&"ward", self)


# A blow is landing. True: it does nothing.
func turned_aside() -> bool:
	return false
