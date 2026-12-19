shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief_texture : hint_normal;
uniform float relief_strength = 0.0;
uniform bool portrait = false;
uniform bool pigment = false;
uniform bool hair = false;
uniform bool iris = false;
uniform bool portrait_neck = false;

#include "res://framework/rendering/actors/JawInk.gdshaderinc"
uniform float chin_height = 0.0;
uniform mat4 to_actor;
uniform bool gallery_skin = false;
varying vec3 jaw_position;

void vertex() {
    vec3 p = (to_actor * vec4(VERTEX,1.0)).xyz;
    if (gallery_skin) p = vec3(UV2,COLOR.r+COLOR.g/255.0-0.5);
    jaw_position = (p - vec3(0.0,chin_height,0.0))*1000.0;
}

// Camera-space illustration light. No scene exposure, ambient or specular lobes.
void fragment() {
    vec3 ink = base_color.rgb * texture(base_texture, UV).rgb;
    vec3 n = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
    vec3 key = normalize(vec3(-0.42, 0.63, 0.66));
    float relief = 0.0;
    if (relief_strength > 0.0) {
        vec2 slope = texture(relief_texture, UV).rg * 2.0 - 1.0;
        vec3 delta = (TANGENT * slope.x + BINORMAL * slope.y) * relief_strength;
        relief = dot(delta, key);
        vec3 n_rel = n + delta;
        n = length(n_rel) > 1e-4 ? normalize(n_rel) : n;
    }
    float facing = dot(n, key);
    float shade = 1.0 - smoothstep(0.12, 0.18, facing);
    float detail = smoothstep(0.023, 0.066, -relief);
    if (portrait) {
        shade = 0.56 * (1.0 - smoothstep(-0.16, -0.04, facing));
    }
    vec3 col = ink * mix(vec3(1.04, 1.025, 1.02), vec3(0.82, 0.63, 0.60), shade);
    col *= mix(vec3(1.0), vec3(0.90, 0.79, 0.76), detail);
    if (hair) {
        float band = smoothstep(0.68, 0.72, facing) * (1.0 - smoothstep(0.81, 0.85, facing));
        col = mix(vec3(0.019,0.012,0.015), vec3(0.060,0.038,0.032), smoothstep(0.12,0.16,facing));
        col += vec3(0.051,0.031,0.018)*band;
    }
    if (pigment) {
        col = ink;
        if (iris) {
            col *= mix(vec3(0.68),vec3(4.1,2.9,1.65),smoothstep(-0.16,0.22,-n.y));
        }
    }
    if (portrait_neck) {
        vec3 p = jaw_position;
        float neck = smoothstep(-115.0,-65.0,p.y)*smoothstep(0.08,0.40,ink.r);
        vec3 wash = neck_wash(p,NORMAL,chin_height < 1.5);
        col = mix(col,jaw_ink(wash,p,chin_height < 1.5),neck);
    } else if (chin_height > 0.0) {
        col = jaw_ink(col, jaw_position, chin_height < 1.5);
    }
    ALBEDO = col;
}
