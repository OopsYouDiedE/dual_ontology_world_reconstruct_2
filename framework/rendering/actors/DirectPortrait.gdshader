shader_type spatial;
render_mode unshaded, cull_disabled;

// Project in character coordinates so the illustration turns with the head.
uniform mat4 to_actor;
uniform sampler2D drawing : source_color, filter_linear_mipmap, repeat_disable;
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
    vec3 pigment = texture(drawing,source/vec2(textureSize(drawing,0))).rgb;
    float x = abs(pose.x-300.0);
    float y = pose.y;
    float envelope = min(107.0, 8.0+0.88*(446.0-y));
    float weight = smoothstep(55.0,95.0,pose.z)
        * (1.0-smoothstep(envelope-20.0,envelope,x)) * smoothstep(92.0,149.0,y) * (1.0-smoothstep(416.0,439.0,y));
    bool f = top < 3400.0;
    vec2 size = vec2(textureSize(drawing,0));
    // Sample only the interior of each drawing, away from the paper silhouette.
    vec2 side = vec2((f ? 915.0 : 956.0)-pose.z*0.70, (f ? 244.0 : 241.0)+(y-290.0)*0.77);
    side.x = clamp(side.x, f ? 836.0 : 853.0, f ? 881.0 : 916.0);
    side.y = clamp(side.y,120.0,330.0);
    vec3 cheek = textureLod(drawing,side/size,2.5).rgb;
    vec2 rear = vec2((f ? 317.0 : 322.0)-(pose.x-300.0)*0.79,
        (f ? 662.0 : 645.0)+(y-(f ? 97.0 : 81.0))*0.89);
    rear.y = clamp(rear.y,696.0,962.0);
    vec3 back = texture(drawing,rear/size).rgb;
    vec3 skin = mix(cheek,back,smoothstep(-30.0,94.0,-pose.z));
    skin = mix(skin,vec3(0.91,0.52,0.30),smoothstep(374.0,448.0,y));
    if (ear) {
        vec2 local = (vec2(300.0-pose.z,y)-(f ? vec2(265.6,250.0) : vec2(265.8,229.7)))
            / (f ? vec2(89.1,106.6) : vec2(91.0,121.4));
        vec2 helix = mix(f ? vec2(903.0,215.0) : vec2(930.0,209.0),
                         f ? vec2(960.0,306.0) : vec2(995.0,310.0),local);
        float falloff = 1.0-smoothstep(0.29,0.49,length(local-vec2(0.5)));
        float outer = smoothstep(100.0,132.0,x);
        skin = mix(skin,texture(drawing,helix/size).rgb,falloff*outer*0.70);
        weight = 0.0;
    }
    ALBEDO = jaw_ink(mix(skin,pigment,weight), vec3(pose.x-300.0, (f ? 454.0 : 462.0)-y,pose.z)*0.5, f);
}
