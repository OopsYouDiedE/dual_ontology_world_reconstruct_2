shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://framework/rendering/actors/HairLight.gdshaderinc"

uniform bool ribbon = false;

void fragment() {
    if (ribbon) {
        vec3 n = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
        float light = dot(n, normalize(vec3(-0.35,0.68,0.72)));
        vec3 red = mix(vec3(0.24,0.014,0.006),vec3(0.76,0.096,0.024),smoothstep(-0.4,0.96,light));
        ALBEDO = red*(1.0-0.52*smoothstep(0.65,0.97,1.0-max(n.z,0.0)));
    } else {
        ALBEDO = hair_color(NORMAL, BINORMAL, VIEW, texture(paint,UV).rgb, COLOR.rgb, UV2);
    }
}
