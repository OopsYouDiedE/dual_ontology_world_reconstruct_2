// Portrait lighting is in camera space, shared by both coverage modes.
// The glTF importer flips Blender's root-to-tip V in the second UV set.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gloss : hint_range(0.0, 2.0) = 1.0;
uniform float transfer : hint_range(0.0, 1.0) = 1.0;
uniform vec3 key_dir = vec3(-0.38, 0.84, 0.44);
uniform vec3 back_dir = vec3(0.88, 0.66, -0.64);

vec3 hair_color(vec3 n, vec3 flow, vec3 eye, vec3 pigment, vec3 weights, vec2 uv) {
    n = length(n) > 1e-4 ? normalize(n) : vec3(0.0, 0.0, 1.0);
    flow = length(flow) > 1e-4 ? normalize(flow) : vec3(0.0, 1.0, 0.0);
    eye = length(eye) > 1e-4 ? normalize(eye) : vec3(0.0, 0.0, 1.0);
    vec3 key = length(key_dir) > 1e-4 ? normalize(key_dir) : vec3(0.0, 1.0, 0.0);
    vec3 back = length(back_dir) > 1e-4 ? normalize(back_dir) : vec3(0.0, 0.0, -1.0);
    float ndl = dot(n,key);
    vec3 coffee = vec3(0.015,0.009,0.011);
    vec3 chestnut = vec3(0.030,0.018,0.016);
    vec3 light = vec3(0.047,0.029,0.025);
    vec3 body = mix(coffee,chestnut,smoothstep(-0.18,0.30,ndl));
    body = mix(body,light,smoothstep(0.55,0.94,ndl));
    body += vec3(0.011,0.002,0.0004)*(1.0-smoothstep(0.0,0.16,abs(ndl)));
    vec3 ink = mix(vec3(1.0),clamp(pigment/vec3(0.054,0.027,0.021),0.23,1.85),transfer);
    float inv_v = clamp(1.0-uv.y,0.0,1.0);
    float inv_v2 = inv_v * inv_v;
    float tip = max(weights.g, inv_v2 * inv_v2);
    vec3 h_raw = eye + key;
    vec3 h = length(h_raw) > 1e-4 ? normalize(h_raw) : n;
    float slope = dot(flow,h)+0.036*sin(uv.x*17.0+uv.y*3.0);
    float anisotropy = 1.0-smoothstep(0.03,0.39,abs(slope));
    float band = 1.0-smoothstep(0.01,0.12,abs(dot(n,h)-0.87));
    float shine = band*(0.29+0.96*anisotropy)*smoothstep(0.06,0.78,ndl);
    float fresnel = pow(max(1.0-clamp(dot(n,eye),0.0,1.0), 1e-4), 2.2);
    float rim = smoothstep(-0.2,0.65,dot(-back,eye))*smoothstep(-0.18,0.65,dot(n,back));
    rim *= fresnel*(0.16+0.49*tip);
    vec3 side_raw = vec3(back.xy, 0.0);
    vec3 side_dir = length(side_raw) > 1e-4 ? normalize(side_raw) : vec3(1.0, 0.0, 0.0);
    float side_light = smoothstep(0.15,0.96,dot(n,side_dir));
    float stroke = 1.0-smoothstep(0.01,0.064,abs(uv.x-0.14));
    float lint = smoothstep(0.67,0.80,weights.g)*(1.0-smoothstep(0.60,0.94,tip)*0.23);
    float facing = smoothstep(-0.10,0.68,dot(-back,eye));
    float wrap = side_light*(0.43+0.57*fresnel)*facing;
    rim += wrap*(1.45*lint+1.21*stroke+0.20*tip);
    // Short accents on the lit flank. Keep the centre of the mass dark.
    float brush = 1.0-smoothstep(0.01,0.047,abs(uv.x-0.73-0.066*sin(uv.y*5.0)));
    rim += facing * (brush+0.11)*(side_light*side_light*side_light)*0.61;
    body *= weights.r*(0.96+0.08*weights.b);
    body += gloss*vec3(0.171,0.087,0.049)*shine;
    return body*ink + gloss*vec3(0.86,0.34,0.074)*rim*mix(vec3(0.49),ink,0.51);
}
