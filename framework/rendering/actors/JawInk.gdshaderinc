// A soft internal crease on the lower face, measured in actor-space millimetres.
// The depth term carries the line back toward the ear as the head turns.
vec3 jaw_ink(vec3 color, vec3 p, bool female) {
    float half_width = abs(p.x);
    float cut = (female ? 0.010 : 0.013)*p.x*p.x + 0.22*(65.0-p.z) - (female ? 3.1 : 1.4);
    float d = p.y-cut;
    float aa = max(length(vec2(dFdx(d),dFdy(d))),0.08);
    float ink = 1.0-smoothstep(0.47-aa*0.58,0.47+aa*0.58,abs(d));
    ink *= smoothstep(19.0,37.0,p.z)*(1.0-smoothstep(36.0,46.0,half_width));
    return mix(color,vec3(0.133,0.042,0.024),min(1.0,0.62+0.34*aa)*ink);
}

// Both sides of the head/body material boundary use the same light and pigment.
vec3 neck_wash(vec3 p, vec3 n, bool female) {
    vec3 ink = female ? vec3(0.905,0.503,0.275) : vec3(0.88,0.508,0.275);
    float facing = dot(n,normalize(vec3(-0.42,0.63,0.66)));
    float beneath = p.y + 23.0 - 0.014*p.x*p.x;
    float contact = smoothstep(-14.0,15.0,beneath)*smoothstep(-14.0,32.0,p.z);
    float side = 1.0-smoothstep(-0.42,0.65,facing);
    vec3 wash = ink * mix(vec3(1.07,1.096,1.14), vec3(0.89,0.76,0.71),side);
    wash *= mix(vec3(1.0),vec3(0.76,0.58,0.49),contact*(female ? 1.0 : 0.28));
    return wash;
}
