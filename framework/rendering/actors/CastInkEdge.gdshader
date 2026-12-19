shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;
#include "res://framework/rendering/actors/ClothMotion.gdshaderinc"
// Zoned ink edge for cast heroes: an inverted hull drawn as the next pass of materials whose name
// contains `_Ink` (ProductionCast). The width is in pixels at 1080p; when the mesh carries the
// `ink` vertex colour (vertex color ink weight) its red channel scales the
// width per vertex, so the detective's jawline / chin / nose ridge get a full line and the eyes and
// lips none. Weight 0 collapses the hull onto the surface (no line, no depth bias).

uniform vec4 edge_color : source_color = vec4(0.055, 0.045, 0.05, 1.0);
uniform float edge_px : hint_range(0.0, 6.0) = 1.7;
uniform bool use_vertex_weight = false;

// Optional actor-space falloff for unpainted, static portrait meshes.
uniform float chin_height = 0.0;
uniform mat4 to_actor;
uniform bool gallery_skin = false;
uniform bool painted_lids = false;
varying float lid_mask;

void vertex() {
    VERTEX += cloth_motion(UV2, VERTEX);
    VERTEX = fold_hem(UV2, VERTEX, MODEL_MATRIX);
    VERTEX = trim_trouser_clipping(UV2, VERTEX);
	lid_mask = 0.0;
	float weight = use_vertex_weight ? COLOR.r : 1.0;
	if (chin_height > 0.0) {
		vec3 p = (to_actor * vec4(VERTEX,1.0)).xyz;
		if (gallery_skin) p = vec3(UV2,COLOR.r+COLOR.g/255.0-0.5);
		if (painted_lids) {
			// Leave the internal orbital edge to the illustrated upper/lower lids.
			float y = p.y - (chin_height < 1.5 ? 1.524 : 1.625);
			lid_mask = (1.0-smoothstep(0.010,0.016,abs(y)))
				* smoothstep(0.031,0.047,p.z)*smoothstep(0.006,0.012,abs(p.x));
		}
		float jaw = (1.0 - smoothstep(0.018,0.041,p.y-chin_height))
			* smoothstep(0.001,0.038,p.z);
		weight *= mix(0.68,1.0,jaw);
		if (painted_lids) {
			// The lip roll projects over the chin from above. Taper its
			// hull here to leave only the painted seam inside the mouth.
			mat4 actor_in_view = gallery_skin ? MODELVIEW_MATRIX : (MODELVIEW_MATRIX * inverse(to_actor));
			float pitch = actor_in_view[1].z;
			float lip_y = chin_height < 1.5 ? 1.475 : 1.570;
			float roll = (1.0-smoothstep(0.005,0.011,abs(p.y-lip_y)))
				* smoothstep(0.059,0.069,p.z)*(1.0-smoothstep(0.011,0.022,abs(p.x)));
			// Keep a fine silhouette where the far lip meets the background.
			float yaw = actor_in_view[0].z;
			float outer = smoothstep(0.004,0.009,-p.x*sign(yaw));
			weight *= 1.0-(0.95-(chin_height < 1.5 ? 0.42 : 0.0)*outer)*roll*smoothstep(0.08,0.28,pitch);
		}
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n_raw = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec3 n = length(n_raw) > 1e-4 ? normalize(n_raw) : vec3(0.0, 0.0, 1.0);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float dist_scale = mix(1.0, 0.55, smoothstep(4.0, 22.0, clip.w));
	float px = edge_px * weight * dist_scale * VIEWPORT_SIZE.y / 1080.0;
	POSITION = clip;
	POSITION.xy += dir / max(length(dir), 0.001) * 2.0 * px * clip.w / VIEWPORT_SIZE;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z += 0.000025 * clip.w * weight;
#else
	POSITION.z -= 0.000025 * clip.w * weight;
#endif
}

void fragment() {
	if (lid_mask > 0.5) {
		discard;
	}
	ALBEDO = edge_color.rgb;
}
