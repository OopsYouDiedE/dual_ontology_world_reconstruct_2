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
#include "res://framework/rendering/actors/JawInk.gdshaderinc"
varying vec2 eye_plane;
varying vec3 head_mm;
uniform vec4 controls[64];
uniform int count;
varying vec3 pose;
varying vec2 source;

void vertex() {
    vec3 v = (to_actor * vec4(VERTEX,1.0)).xyz * 2000.0;
    bool f = top < 3400.0;
    vec3 local = vec3(v.x, v.y-(f ? 3048.0 : 3250.0), v.z)*0.5;
    head_mm = local;
    if (eye_study > 2.5) {
        mat3 orientation = mat3(MODELVIEW_MATRIX*inverse(to_actor));
        eye_plane = (orientation*local).xy * vec2(1.0,-1.0);
    } else {
        eye_plane = vec2(0.0);
    }
    // Recover the original jaw coordinates for the ink and lip registration.
    // Invert the smooth lift in orbit_relief.py, leaving the actual mesh in place.
    float h = local.y;
    float lift = (f ? 0.35 : 4.25)+(f ? 2.9 : 6.1)*smoothstep(0.0,27.0,78.0-local.z);
    float falloff = smoothstep(4.0,41.0,local.z);
    float jaw = 0.0;
    for (int step = 0; step < 6; step++) {
        jaw = smoothstep(50.0,84.0,-h)*smoothstep(-147.0,-103.0,h)*falloff;
        h = local.y-jaw*lift;
    }
    pose = vec3(300.0+v.x/(1.0-(f ? 0.12 : 0.075)*jaw),top-v.y+2.0*jaw*lift,v.z);
    vec2 delta = pose.xy-centre;
    source = origin + axis_x*delta.x + axis_y*delta.y;
    for(int i=0; i<count; i++) {
        vec2 d = pose.xy-controls[i].xy;
        source += controls[i].zw*exp(-dot(d,d)/2178.0);
    }
}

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
    if (eye_study == 1.0 && !ear) {
        // Profile art registered by the iris apex and outer canthus.
        // The side chart follows depth across the curved lid and sclera.
        vec2 px = vec2((f ? 793.0 : 789.0) + ((f ? 71.5 : 70.0)-head_mm.z)*1.85,
                       (f ? 239.0 : 231.0)-head_mm.y*1.90);
        float eye = smoothstep(767.0,778.0,px.x)*(1.0-smoothstep(839.0,853.0,px.x));
        eye *= smoothstep(206.0,217.0,px.y)*(1.0-smoothstep(257.0,270.0,px.y));
        eye *= smoothstep(5.0,11.0,head_mm.x);
        color = mix(color,texture(drawing,px/size,-0.5).rgb,eye);
    }
    if (eye_study > 2.5 && !ear) {
        // Only the eye band uses the downcast expression in the lower-right
        // study. Its two pupil anchors are in actor millimetres after rotation.
        vec2 from = f ? vec2(-63.17,18.95) : vec2(-59.25,22.74);
        vec2 to = f ? vec2(-15.58,27.63) : vec2(-11.66,30.04);
        float t = (eye_plane.x-from.x)/(to.x-from.x);
        vec2 left = f ? vec2(775.0,918.0) : vec2(798.0,932.0);
        vec2 right = f ? vec2(860.0,932.0) : vec2(902.0,944.0);
        vec2 px = mix(left,right,t);
        float dy = eye_plane.y-mix(from.y,to.y,t);
        px.y += dy*(f ? 1.79 : 2.08);
        float edge = smoothstep(f ? 751.0 : 770.0,f ? 761.0 : 781.0,px.x);
        edge *= 1.0-smoothstep(f ? 899.0 : 951.0,f ? 921.0 : 973.0,px.x);
        float lid = smoothstep(-28.0,-18.0,dy)*(1.0-smoothstep(10.0,16.0,dy));
        float bridge = smoothstep(0.0,5.0,abs(eye_plane.x-mix(from.x,to.x,0.44)));
        vec3 study = texture(drawing,px/size,-0.45).rgb;
        color = mix(color,study,lid*edge*bridge*smoothstep(65.0,97.0,pose.z));
    }
    color *= mix(vec3(1.0),vec3(0.91,0.79,0.73),shade*(1.0-weight)*(f ? 0.88 : 0.56));
    color *= mix(vec3(1.0),vec3(0.95,0.84,0.76),mask);
    float rim = 1.0-smoothstep(0.02,0.35,abs(NORMAL.z));
    color += vec3(0.18,0.12,0.058)*rim*mask*smoothstep(0.0,0.55,diffuse);
    vec3 p = head_mm + vec3(0.0,f ? 81.0 : 96.0,0.0);
    float under = 1.0-smoothstep(28.0,65.0,p.z);
    color *= mix(vec3(1.0),vec3(0.79,0.62,0.53),under*smoothstep(375.0,444.0,y)*(f ? 1.0 : 0.32));
    float seam = smoothstep(340.0,385.0,y)*(1.0-smoothstep(14.0,52.0,p.z));
    color = mix(color,neck_wash(p,NORMAL,f),seam);
    ALBEDO = jaw_ink(color,p,f);
}
