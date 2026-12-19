shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://framework/rendering/actors/ClothMotion.gdshaderinc"

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pen : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int panel = 0;
uniform bool fabric_tint_highlights = false;
uniform bool stage_lock_shade = false;
uniform float stage_skin_blend = 0.0;
varying vec3 pigment_world_normal;

void vertex() {
    VERTEX += cloth_motion(UV2, VERTEX);
    VERTEX = fold_hem(UV2, VERTEX, MODEL_MATRIX);
    VERTEX = trim_trouser_clipping(UV2, VERTEX);
    vec3 world_n = MODEL_NORMAL_MATRIX * NORMAL;
    float world_n_len = length(world_n);
    pigment_world_normal = world_n_len > 1e-4 ? world_n / world_n_len : vec3(0.0, 1.0, 0.0);
}

void fragment() {
    vec3 color = COLOR.rgb;
    float cloth_base = dot(color, vec3(0.2126, 0.7152, 0.0722));
    float dark_textile = 1.0 - smoothstep(0.02, 0.10, cloth_base);
    if (panel == 1 || panel == 2) {
        color = texture(illustration, UV).rgb;
    } else if (panel == 3) {
        float ink = (texture(pen, UV).r * 255.0 - 128.0) / 127.0;
        vec3 target = ink < 0.0 ? vec3(0.011, 0.017, 0.015) : vec3(0.94, 0.73, 0.56);
        if (fabric_tint_highlights && ink > 0.0) {
            target = clamp(color * 1.35 + vec3(0.012, 0.010, 0.008), vec3(0.0), vec3(1.0));
        }
        color = mix(color, target, min(abs(ink), 1.0));
    }
    float wn_len = length(pigment_world_normal);
    vec3 wn = wn_len > 1e-4 ? pigment_world_normal / wn_len : vec3(0.0, 1.0, 0.0);
    vec3 key_d = normalize(vec3(-0.36, 0.76, 0.52));
    if (panel >= 2 && dot(wn, key_d) < -0.08) {
        color *= vec3(0.67, 0.63, 0.69);
    }
    if (panel == 3 && fabric_tint_highlights) {
        // Restrict the diffuse lift to very dark base pigments so pale trims
        // and the warm jacket keep their authored colors.
        float textile_band = smoothstep(-0.45, 0.75, dot(wn, key_d));
        color += dark_textile * mix(vec3(0.025, 0.029, 0.036), vec3(0.085, 0.097, 0.125), textile_band);
    }
    if (panel == 3 && stage_lock_shade) {
        vec3 lit = normalize(vec3(-0.42, 0.72, 0.55));
        float band = smoothstep(-0.25, 0.8, dot(wn, lit));
        float mark = clamp((texture(pen, UV).r * 255.0 - 128.0) / 127.0, -0.8, 0.6);
        vec3 low = vec3(0.14, 0.090, 0.065);
        vec3 high = vec3(0.45, 0.33, 0.25);
        color = mix(max(COLOR.rgb * 1.4, low), high, 0.65 * band);
        color *= 1.0 + 0.28 * mark;
    }
    if (panel == 0 && stage_skin_blend > 0.0) {
        // Match the cast exporter’s two authored bare-skin palette entries.
        // The satin, eyes, hardware, shirts and portrait textures stay unchanged.
        float skin_distance = min(length(color - vec3(0.8469,0.4969,0.2582)),
                                  length(color - vec3(0.9047,0.5029,0.2747)));
        float skin = 1.0 - smoothstep(0.012,0.048,skin_distance);
        vec3 balanced = mix(color, vec3(0.77,0.60,0.48), 0.8);
        float cast_shade = mix(0.87,1.05,smoothstep(-0.55,0.45,dot(wn,key_d)));
        color = mix(color, balanced*cast_shade, skin*stage_skin_blend);
    }
    ALBEDO = color;
}
