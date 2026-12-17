shader_type spatial;
render_mode unshaded, cull_disabled;

// Project in character coordinates so the illustration turns with the head.
uniform mat4 to_actor;
uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 origin;
uniform vec2 centre;
uniform vec2 axis_x;
uniform vec2 axis_y;
uniform float top;
uniform bool ear;
uniform vec4 controls[64];
uniform int count;
varying vec3 pose;
varying vec2 source;

void vertex() {
    vec3 v = (to_actor * vec4(VERTEX,1.0)).xyz * 2000.0;
    pose = vec3(300.0+v.x,top-v.y,v.z);
    vec2 delta = pose.xy-centre;
    source = origin + axis_x*delta.x + axis_y*delta.y;
    for(int i=0; i<count; i++) {
        vec2 d = pose.xy-controls[i].xy;
        source += controls[i].zw*exp(-dot(d,d)/2178.0);
    }
}

#include "res://framework/rendering/actors/JawInk.gdshaderinc"

void fragment() {
    vec2 uv = source/vec2(textureSize(drawing,0));
    // Preserve painted lid and lip edges through the final 2x downsample.
    vec3 pigment = texture(drawing,uv,-0.45).rgb;
    vec3 broad = textureLod(drawing,uv,1.35).rgb;
    pigment = max(vec3(0.0), pigment + clamp((pigment-broad)*0.12,vec3(-0.055),vec3(0.04)));
    float x = abs(pose.x-300.0);
    float y = pose.y;
    float envelope = min(107.0, 8.0+0.88*(446.0-y));
    float weight = smoothstep(55.0,95.0,pose.z)
        * (1.0-smoothstep(envelope-20.0,envelope,x)) * smoothstep(92.0,149.0,y) * (1.0-smoothstep(416.0,439.0,y));
    bool f = top < 3400.0;
    vec2 size = vec2(textureSize(drawing,0));
    // Sample only the interior of each drawing, away from the paper silhouette.
    vec2 side = vec2((f ? 915.0 : 956.0)-pose.z*0.70, (f ? 244.0 : 241.0)+(y-290.0)*0.77);
    side.x = clamp(side.x, f ? 836.0 : 853.0, f ? 863.0 : 916.0);
    side.y = clamp(side.y,120.0,330.0);
    vec3 cheek = textureLod(drawing,side/size,2.5).rgb;
    vec2 rear = vec2((f ? 317.0 : 322.0)-(pose.x-300.0)*0.79,
        (f ? 662.0 : 645.0)+(y-(f ? 97.0 : 81.0))*0.89);
    rear.x = clamp(rear.x,222.0,411.0);
    rear.y = clamp(rear.y,696.0,962.0);
    vec3 back = texture(drawing,rear/size).rgb;
    vec3 skin = mix(cheek,back,smoothstep(-30.0,94.0,-pose.z));
    skin = mix(skin,vec3(0.91,0.52,0.30),smoothstep(374.0,448.0,y));
    if (ear) {
        vec2 local = (vec2(300.0-pose.z,y)-(f ? vec2(265.6,250.0) : vec2(265.8,229.7)))
            / (f ? vec2(89.1,106.6) : vec2(91.0,121.4));
        vec2 helix = mix(f ? vec2(903.0,215.0) : vec2(930.0,209.0),
                         f ? vec2(960.0,306.0) : vec2(995.0,310.0),local);
        // Follow the diagonal of the pinna. Depth alone folds its front rim.
        float u = (x - (f ? 108.0 : 104.0) - 0.24*pose.z + 8.0*(local.y-0.5))/36.0;
        vec2 front = mix(f ? vec2(381.0,240.0) : vec2(419.0,230.0),
                         f ? vec2(417.0,316.0) : vec2(454.0,316.0),
                         clamp(vec2(u,local.y),vec2(0.0),vec2(1.0)));
        float outer = smoothstep(108.0,123.0,x)*smoothstep(0.05,0.25,local.y);
        vec3 fold = mix(texture(drawing,front/size).rgb,texture(drawing,helix/size).rgb,
                        smoothstep(0.33,0.84,u)*0.65);
        skin = mix(skin,fold,outer*(1.0-smoothstep(0.36,0.56,length(local-0.5))));
        weight = 0.0;
    }
    // Use a smooth head proxy for the light terminator. The drawing already
    // contains key light around the eyes, nose and lips.
    vec3 proxy = normalize(vec3((pose.x-300.0)*1.25, (274.0-y)*0.79,pose.z+12.0));
    float diffuse = dot(proxy,normalize(vec3(-0.38,0.60,0.70)));
    float shade = 1.0-smoothstep(-0.18,0.32,diffuse);
    float border = smoothstep(65.0,119.0,x) * smoothstep(155.0,245.0,y);
    float jaw = smoothstep(326.0,445.0,y) * smoothstep(17.0,76.0,x);
    float mask = max(border,jaw)*(f ? 0.78 : 0.48);
    vec3 color = mix(skin,pigment,weight);
    color *= mix(vec3(1.0),vec3(0.91,0.79,0.73),shade*(1.0-weight)*(f ? 0.88 : 0.56));
    color *= mix(vec3(1.0),vec3(0.95,0.84,0.76),mask);
    float rim = 1.0-smoothstep(0.02,0.35,abs(NORMAL.z));
    color += vec3(0.18,0.12,0.058)*rim*mask*smoothstep(0.0,0.55,diffuse);
    vec3 p = vec3(pose.x-300.0, (f ? 454.0 : 462.0)-y,pose.z)*0.5;
    float under = 1.0-smoothstep(28.0,65.0,p.z);
    color *= mix(vec3(1.0),vec3(0.79,0.62,0.53),under*smoothstep(375.0,444.0,y)*(f ? 1.0 : 0.32));
    float seam = smoothstep(340.0,385.0,y)*(1.0-smoothstep(14.0,52.0,p.z));
    color = mix(color,neck_wash(p,NORMAL,f),seam);
    ALBEDO = jaw_ink(color,p,f);
}
