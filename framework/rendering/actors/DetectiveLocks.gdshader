shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool ribbon = false;

void fragment() {
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    float light = dot(n, normalize(vec3(-0.35,0.68,0.72)));
    float edge = 1.0 - max(n.z,0.0);
    float grain = sin(UV.x*175.93+sin(UV.y*9.0)*0.7);
    float sheen = smoothstep(0.77,0.99,light+grain*0.034);
    vec3 col = mix(vec3(0.012,0.008,0.009),vec3(0.038,0.025,0.024),smoothstep(-0.35,0.87,light));
    col += vec3(0.115,0.062,0.034)*sheen;
    col *= 1.0+grain*0.09;
    col *= 1.0-0.58*smoothstep(0.53,0.92,edge);
    col += vec3(0.21,0.094,0.035)*smoothstep(0.78,0.97,edge)*max(n.x*0.76+n.y,0.0);
    if (ribbon) {
        col = mix(vec3(0.24,0.014,0.006),vec3(0.76,0.096,0.024),smoothstep(-0.4,0.96,light));
        col *= 1.0-0.52*smoothstep(0.65,0.97,edge);
    }
    ALBEDO = col;
}
