shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://framework/rendering/actors/ClothMotion.gdshaderinc"

uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pen : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int panel = 0;

void vertex() {
    VERTEX += cloth_motion(UV2, VERTEX);
}

void fragment() {
    vec3 color = COLOR.rgb;
    if (panel == 1 || panel == 2) {
        color = texture(illustration, UV).rgb;
    } else if (panel == 3) {
        float ink = (texture(pen, UV).r * 255.0 - 128.0) / 127.0;
        vec3 target = ink < 0.0 ? vec3(0.011, 0.017, 0.015) : vec3(0.94, 0.73, 0.56);
        color = mix(color, target, min(abs(ink), 1.0));
    }
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    if (panel >= 2 && dot(n, normalize(vec3(-0.52, 0.68, 0.63))) < -0.08) {
        color *= vec3(0.67, 0.63, 0.69);
    }
    ALBEDO = color;
}
