shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gloss : hint_range(0.0, 2.0) = 1.0;
uniform bool card = false;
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
    if (!ribbon) {
        vec4 ink = texture(paint, UV);
        // Interpolated glTF bitangent follows the length of each card.
        vec3 axis = normalize(BINORMAL);
        vec3 half_dir = normalize(VIEW + normalize(vec3(-0.46,0.89,0.36)));
        float slope = abs(dot(axis,half_dir));
        float breakup = grain*0.048 + clamp(ink.r-0.044,-0.04,0.08)*0.8;
        float band = 1.0-smoothstep(0.035,0.44,slope+breakup);
        float line = 1.0-smoothstep(0.012,0.18,slope+breakup);
        float facing = smoothstep(0.08,0.9,dot(n,half_dir));
        float strands = 0.62+0.18*grain+0.48*smoothstep(0.025,0.12,ink.r);
        if (card && ink.a < 0.22) {
            discard;
        }
        float broad = smoothstep(0.16,0.87,light);
        vec3 pigment = ink.rgb * (0.39+0.8*broad);
        col = mix(col,pigment,card ? 0.62 : 0.45);
        col += gloss*facing*strands*(vec3(0.082,0.046,0.034)*band
            +vec3(0.098,0.054,0.033)*line);
        float rim = smoothstep(0.58,0.99,edge)*max(0.0,n.x+0.72*n.y);
        col += gloss*vec3(0.54,0.248,0.083)*rim*strands;
        col += vec3(0.205,0.103,0.043)*smoothstep(0.68,0.98,edge)*max(0.0,n.x+n.y*0.75);
    }
    if (ribbon) {
        col = mix(vec3(0.24,0.014,0.006),vec3(0.76,0.096,0.024),smoothstep(-0.4,0.96,light));
        col *= 1.0-0.52*smoothstep(0.65,0.97,edge);
    }
    ALBEDO = col;
}
