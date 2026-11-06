# 状态机：每个状态是独立子节点，避免单个巨型 match。
class_name StateMachine
extends Node

@export var initial_state: StringName = &"Idle"

var states: Dictionary = {}
var current = null
var current_name: StringName = &""
var player = null


func setup(owner_node) -> void:
	player = owner_node
	for child in get_children():
		if child.has_method("enter") and child.has_method("physics_update"):
			states[StringName(child.name)] = child
			child.state_machine = self
			child.player = player
	change_state(initial_state)


func physics_update(delta: float) -> void:
	if current != null:
		current.physics_update(delta)


func change_state(next: StringName, msg := {}) -> void:
	if current != null:
		current.exit()
	current = states.get(next)
	if current == null:
		push_error("StateMachine: 缺少状态 %s" % next)
		return
	current_name = next
	current.enter(msg)
