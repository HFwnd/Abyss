# M0 运行期状态。局外存档、菜单与解锁不在 M0 范围。
extends Node

var current_character: StringName = &"ch01_fei"
var debug_draw := false
var player: Node2D = null
var camera: Camera2D = null


func register_player(value: Node2D) -> void:
	player = value


func register_camera(value: Camera2D) -> void:
	camera = value
