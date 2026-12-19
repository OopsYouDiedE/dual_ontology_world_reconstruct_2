// 1 is the profile, all other views retain the frontal paint. Slot 6 follows the cloth controls.
instance uniform float eye_study : instance_index(6) = 0.0;

vec3 jaw_ink(vec3 color, vec3 p, bool female) {
    vec3 head_mm = p - vec3(0.0,female ? 81.0 : 96.0,0.0);
    // Registered frontal arc, flatter across the pad and steeper at the jaw angle.
    float r = abs(head_mm.x);
    float rise = (female ? 0.80 : 0.97)*(sqrt(r*r+169.0)-13.0);
    float outer_r = max(0.0, r - 27.0);
    rise += 0.006 * outer_r * outer_r;
    float d = head_mm.y+(female ? 80.5 : 86.6)-rise-0.055*(65.0-head_mm.z);
    // In profile, the jaw runs from the chin pad to the angle below
    // the ear. Width alone folds back on itself across the cheek.
    if (eye_study == 1.0) {
        float run = max(0.0, (female ? 71.0 : 69.0)-head_mm.z);
        d = head_mm.y+(female ? 80.1 : 86.8)-0.49*(sqrt(run*run+64.0)-8.0)-0.0012*run*run;
    }
    float aa = max(length(vec2(dFdx(d),dFdy(d))),0.08);
    float width = min(0.90,1.48*aa);
    float ink = 1.0-smoothstep(width-aa*0.48,width+aa*0.48,abs(d));
    if (eye_study == 1.0) {
        ink *= smoothstep(-1.0,18.0,head_mm.z)*(1.0-smoothstep(69.0,74.0,head_mm.z));
    } else {
        ink *= smoothstep(10.0,30.0,head_mm.z)*(1.0-smoothstep(40.0,48.0,abs(head_mm.x)));
    }
    float contact = smoothstep(-0.1,2.0,-d)*(1.0-smoothstep(2.0,16.0,-d));
    color *= mix(vec3(1.0),vec3(0.89,0.77,0.69),contact*smoothstep(-4.0,28.0,head_mm.z));
    return mix(color,vec3(0.075,0.020,0.011),ink);
}

// Both sides of the head/body material boundary use the same light and pigment.
vec3 neck_wash(vec3 p, vec3 n, bool female) {
    vec3 ink = female ? vec3(0.905,0.503,0.275) : vec3(0.88,0.508,0.275);
    vec3 n_safe = length(n) > 1e-4 ? normalize(n) : vec3(0.0, 0.0, 1.0);
    float facing = dot(n_safe, normalize(vec3(-0.42, 0.63, 0.66)));
    float beneath = p.y + 23.0 - 0.014*p.x*p.x;
    float contact = smoothstep(-14.0,15.0,beneath)*smoothstep(-14.0,32.0,p.z);
    float side = 1.0-smoothstep(-0.42,0.65,facing);
    vec3 wash = ink * mix(vec3(1.07,1.096,1.14), vec3(0.89,0.76,0.71),side);
    wash *= mix(vec3(1.0),vec3(0.76,0.58,0.49),contact*(female ? 1.0 : 0.28));
    return wash;
}
