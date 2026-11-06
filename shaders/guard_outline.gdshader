// 受击分类描边：在角色轮廓外一圈绘制颜色，不填充内部。
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.35, 0.65, 1.0, 1.0);
uniform float outline_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float outline_width : hint_range(0.0, 8.0) = 2.0;

void fragment() {
	vec4 tint = COLOR;
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;

	float neighbor = 0.0;
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
	neighbor = max(neighbor, texture(TEXTURE, UV + vec2(-px.x, -px.y)).a);

	float edge = neighbor * (1.0 - tex.a);
	if (tex.a > 0.001) {
		COLOR = tex * tint;
	} else {
		COLOR = vec4(outline_color.rgb, edge * outline_alpha) * tint;
	}
}
