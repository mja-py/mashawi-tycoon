shader_type spatial;
// Kenney's models are double-sided and some are open shells (lamp hoods, recesses): keep
// their inside faces, as their own materials drew them.
render_mode cull_disabled;
// The surface of every batched imported model (Kenney buildings, roads, street furniture).
// Kenney's kits colour each face from a small gradient palette, which reads as untextured
// plastic. This keeps the palette colour and adds what a real street has:
//  * the shared render-and-sand grain, sampled in world space (one texel density everywhere);
//  * a darker foot where walls meet the ground (no screen-space AO on the web renderer).
// With `stone` on (the city buildings) the palette is read as materials, measured from the
// kit (slate blue-greys are most of every wall, white bands, dark trims, slate roofs) and
// turned into a present-day Dubai tower:
//  * slate walls   -> reflective curtain-wall glass, deep at the street and sky-bright higher
//                     up and at grazing angles, with storey bands and mullions;
//  * white bands   -> warm limestone / champagne aluminium;
//  * dark trims    -> dark bronze;
//  * roofs         -> pale sun-bleached concrete;
//  * after dark (`night`) a scatter of rooms glows warm behind the glass.
// Works in gl_compatibility (no screen textures). Buildings stand unrotated, so faces are
// axis-aligned and the bands can be laid out in world space.

uniform sampler2D palette : source_color, filter_linear_mipmap, hint_default_white;
// What each palette texel stands for, baked by tools/make_world_textures.py (r white band,
// g dark trim, b slate wall, a blue pane). Never judged from the colour here: WebGL decodes the
// shared palette as sRGB while desktop GL may not, so a threshold on colour moves per renderer.
uniform sampler2D classes : hint_default_black, filter_linear_mipmap;
uniform vec4 base_color : source_color = vec4(1.0);
// source_color like StandardMaterial3D's albedo, so boxes, buildings and paving share one grain
uniform sampler2D grain : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float grain_scale = 0.55;
uniform float grain_strength = 1.0;
uniform float stone = 0.0;
uniform vec3 stone_color : source_color = vec3(0.90, 0.84, 0.74);
uniform vec3 bronze_color : source_color = vec3(0.24, 0.20, 0.17);
uniform vec3 roof_color : source_color = vec3(0.80, 0.77, 0.71);
uniform vec3 glass_low : source_color = vec3(0.15, 0.26, 0.31);
uniform vec3 glass_high : source_color = vec3(0.60, 0.72, 0.79);
uniform float glass_top = 3.4;
uniform float storeys = 3.4;
uniform float mullions = 3.2;
uniform float ao_height = 0.32;
uniform float ao_strength = 0.30;
uniform float night = 0.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float tri(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z + 1e-5);
	return texture(grain, p.zy * grain_scale).r * w.x
		+ texture(grain, p.xz * grain_scale).r * w.y
		+ texture(grain, p.xy * grain_scale).r * w.z;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(palette, UV).rgb * base_color.rgb;
	// perceived brightness (roughly sRGB) for the shading of the replacements
	float lum = sqrt(max(dot(c, vec3(0.299, 0.587, 0.114)), 0.0));
	float wall = 1.0 - smoothstep(0.55, 0.75, abs(wnorm.y));
	float roof = smoothstep(0.6, 0.8, wnorm.y);
	float up = clamp(wpos.y / glass_top, 0.0, 1.0);
	float glass = 0.0;
	if (stone > 0.5) {
		vec4 k = texture(classes, UV);
		float white = k.r;
		float dark = k.g;
		float slate = k.b;
		glass = max(slate * wall, k.a);
		// along the face: x on faces looking down the z axis, z on the others
		float along = abs(wnorm.z) > 0.5 ? wpos.x : wpos.z;
		float band = 1.0 - smoothstep(0.0, 0.09, fract(wpos.y * storeys));
		float mull = 1.0 - smoothstep(0.0, 0.06, fract(along * mullions));
		float frame = max(band, mull);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 g = mix(glass_low, glass_high, up) + fres * 0.16;
		// neighbouring panes catch the sky a little differently
		g *= 0.93 + 0.12 * hash(floor(vec2(along * mullions, wpos.y * storeys)));
		g = mix(g, bronze_color * 1.3, frame * 0.85);
		vec3 s = stone_color * (0.86 + 0.16 * lum);
		vec3 r = roof_color * (0.82 + 0.25 * lum);
		vec3 m = c;
		m = mix(m, s, white);
		m = mix(m, bronze_color * (0.9 + 0.4 * lum), dark);
		m = mix(m, s * 0.92, slate * (1.0 - wall));
		m = mix(m, r, roof * (1.0 - dark * 0.6));
		c = mix(m, g, glass);
		// after dark about a quarter of the rooms glow, each a soft warm pane inside its frame,
		// brighter at the ceiling where the lights hang
		vec2 cell = vec2(along * mullions, wpos.y * storeys);
		vec2 f = fract(cell);
		float lit = step(0.74, hash(floor(cell) + 17.0));
		float inset = smoothstep(0.10, 0.22, f.x) * smoothstep(0.90, 0.78, f.x) * smoothstep(0.16, 0.28, f.y) * smoothstep(0.92, 0.80, f.y);
		float warmth = 0.55 + 0.45 * hash(floor(cell) + 3.0);
		// linear values: amber to warm white once on screen
		vec3 lamp = mix(vec3(1.0, 0.34, 0.09), vec3(1.0, 0.62, 0.30), warmth);
		EMISSION = lamp * lit * inset * (0.55 + 0.45 * f.y) * glass * night * 0.85;
	}
	c *= mix(1.0, tri(wpos, wnorm), grain_strength * (1.0 - glass * 0.85));
	// walls catch a little more sky the higher they go, and darken where they meet the ground
	c *= mix(1.0, mix(0.95, 1.04, up), wall * (1.0 - glass));
	c *= 1.0 - ao_strength * (1.0 - smoothstep(0.0, ao_height, wpos.y)) * wall;
	ALBEDO = c;
	ROUGHNESS = mix(0.86, 0.2, glass);
	SPECULAR = mix(0.4, 0.8, glass);
}
