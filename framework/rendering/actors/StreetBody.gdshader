shader_type spatial;
render_mode cull_disabled;
#include "res://framework/rendering/actors/StreetLight.gdshaderinc"

uniform mat4 to_actor;
uniform bool gallery_skin = false;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool female;
uniform bool use_sheet = true;
uniform float relief_strength = 1.0;
varying vec3 rest;
varying vec3 direction;

void vertex() {
    rest = (to_actor * vec4(VERTEX,1.0)).xyz;
    vec3 dir_raw = mat3(to_actor) * NORMAL;
    direction = length(dir_raw) > 1e-4 ? normalize(dir_raw) : vec3(0.0, 0.0, 1.0);
    if (gallery_skin) {
        rest = vec3(UV2,COLOR.r+COLOR.g/255.0-0.5);
        direction.z = COLOR.b*2.0-1.0;
    }
}

// Vertical registration from body_trunk.js and body_sections.js.
// Keep both front and back anchored to the same rest-space cut.
float drawing_row(float y) {
    float a = female ? 222.0 : 191.0;
    float b = female ? 299.0 : 264.0;
    float c = female ? 378.0 : 363.0;
    float d = female ? 474.0 : 463.0;
    float e = female ? 600.0 : 585.0;
    vec2 h = female ? vec2(290.0,390.0) : vec2(199.0,263.0);
    vec2 waist = female ? vec2(517.0,673.0) : vec2(373.0,514.0);
    float knee = female ? 900.0 : 682.0;
    if (y < b) return mix(h.x,h.y,(y-a)/(b-a));
    if (y < c) return mix(h.y,waist.x,(y-b)/(c-b));
    if (y < d) return mix(waist.x,waist.y,(y-c)/(d-c));
    if (y < e) return mix(waist.y,knee,(y-d)/(e-d));
    return knee + (y-e)*(female ? 1.23 : 1.015);
}

void fragment() {
    vec3 base = texture(atlas,UV).rgb;
    if (use_sheet) {
        float y = 450.0 + (0.89-rest.y)*900.0/1.91;
        vec2 center = female ? vec2(218.0,913.0) : vec2(341.0,1180.0);
        float dx = rest.x*900.0/1.91/(female ? 0.6451 : 0.8521);
        vec2 uv = vec2((direction.z > 0.0 ? center.x+dx : center.y-dx),drawing_row(y));
        vec3 pigment = texture(sheet,uv/vec2(textureSize(sheet,0))).rgb;
        // Reject paper, ink, ponytail and swimsuit pixels. Preserve the
        // painted black coverage and fall back to the atlas at silhouettes.
        float skin = smoothstep(0.09,0.24,pigment.r-pigment.g)*smoothstep(0.32,0.60,pigment.r);
        float blend = skin*smoothstep(0.18,0.62,abs(direction.z))*smoothstep(0.14,0.55,base.r);
        blend *= smoothstep(female ? 215.0 : 185.0,female ? 235.0 : 204.0,y);
        blend *= 1.0-smoothstep(805.0,850.0,y);
        // The rear study includes a swept ponytail. Never project that
        // occlusion or the illustrated garment seams onto the skin.
        if (female && direction.z < 0.0) {
            blend *= max(smoothstep(315.0,336.0,y),smoothstep(42.0,66.0,abs(dx)));
        }
        float belt = female ? 425.0 : 410.0;
        blend *= 1.0-smoothstep(belt-24.0,belt-8.0,y)*(1.0-smoothstep(belt+66.0,belt+86.0,y));
        if (female) {
            blend *= 1.0-smoothstep(243.0,260.0,y)*(1.0-smoothstep(321.0,342.0,y));
        }
        base = mix(base,pigment,0.88*blend);
    }
    ALBEDO = base;
    NORMAL_MAP = texture(relief,UV).rgb;
    NORMAL_MAP_DEPTH = relief_strength;
    ROUGHNESS = 0.85;
    SPECULAR = 0.08;
}
