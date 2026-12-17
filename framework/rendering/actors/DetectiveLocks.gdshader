shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gloss : hint_range(0.0, 2.0) = 1.0;
uniform float transfer : hint_range(0.0, 1.0) = 1.0;
uniform bool ribbon = false;

void fragment() {
    vec3 n = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
    float light = dot(n, normalize(vec3(-0.35,0.68,0.72)));
    float edge = 1.0 - max(n.z,0.0);
    vec3 col;
    if (ribbon) {
        col = mix(vec3(0.24,0.014,0.006),vec3(0.76,0.096,0.024),smoothstep(-0.4,0.96,light));
        col *= 1.0-0.52*smoothstep(0.65,0.97,edge);
    } else {
        vec3 ink = mix(vec3(0.034,0.021,0.018), texture(paint, UV).rgb, transfer);
        vec3 half_dir = normalize(VIEW + normalize(vec3(-0.46,0.89,0.36)));
        float slope = abs(dot(normalize(BINORMAL),half_dir));
        float sheen = (1.0-smoothstep(0.04,0.4,slope))*smoothstep(0.12,0.94,dot(n,half_dir));
        float rim = smoothstep(0.74,0.99,edge)*max(0.0,n.x+0.72*n.y);
        col = ink*(0.78+0.37*smoothstep(-0.42,0.88,light));
        col += gloss*(vec3(0.015,0.009,0.006)*sheen+vec3(0.078,0.035,0.015)*rim);
    }
    ALBEDO = col;
}
