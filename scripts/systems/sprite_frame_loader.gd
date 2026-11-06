# 从 manifest.json 组装 SpriteFrames。占位帧与正式帧共用同一套清单格式。
class_name SpriteFrameLoader
extends RefCounted


static func read_meta(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"offset": Vector2(0, -85)}

	var data: Dictionary = parsed
	var canvas: Array = data.get("canvas", [192, 192])
	var w := float(canvas[0]) if canvas.size() > 0 else 192.0
	var h := float(canvas[1]) if canvas.size() > 1 else 192.0
	var feet := float(data.get("feet_y", h - 11.0))
	var anchor_x := float(data.get("anchor_x", w * 0.5))
	return {
		"canvas": Vector2(w, h),
		"feet_y": feet,
		"anchor_x": anchor_x,
		"offset": Vector2(w * 0.5 - anchor_x, h * 0.5 - feet),
	}


static func build(path: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("无法读取动画清单: %s" % path)
		return frames

	var data: Dictionary = parsed
	var base_dir := path.get_base_dir()
	var animations: Dictionary = data.get("animations", {})
	for key: Variant in animations:
		var action := StringName(str(key))
		var info: Dictionary = animations[key]
		frames.add_animation(action)
		frames.set_animation_speed(action, float(info.get("fps", 12)))
		frames.set_animation_loop(action, bool(info.get("loop", false)))
		for file: Variant in info.get("files", []):
			var texture := load(base_dir.path_join(str(file))) as Texture2D
			if texture == null:
				push_error("缺少帧: %s" % file)
				continue
			frames.add_frame(action, texture)
	return frames
