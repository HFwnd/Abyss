// 受击分类描边：在角色轮廓外一圈绘制像素硬边，不填充内部。
// 注意：canvas_item 的 COLOR 在透明像素处会带上贴图 alpha / 颜色，
// 描边分支不能乘以 COLOR，否则透明区域会把描边乘成 0。
// 逐像素采样 1..OUTLINE_PX 的八邻域，再硬阈值输出，避免羽化。
shader_type canvas_item;

const int OUTLINE_PX = 2;

uniform vec4 outline_color : source_color = vec4(0.35, 0.65, 1.0, 1.0);
uniform float outline_alpha : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);

	float neighbor = 0.0;
	for (int i = 1; i <= OUTLINE_PX; i++) {
		vec2 px = TEXTURE_PIXEL_SIZE * float(i);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, px.y)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
		neighbor = max(neighbor, texture(TEXTURE, UV + vec2(-px.x, -px.y)).a);
	}

	float edge = step(0.5, neighbor) * (1.0 - tex.a);
	if (tex.a > 0.001) {
		COLOR = tex * COLOR;
	} else {
		COLOR = vec4(outline_color.rgb, edge * outline_alpha);
	}
}
