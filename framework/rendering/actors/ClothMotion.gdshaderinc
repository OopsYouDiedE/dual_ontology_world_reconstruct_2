// x stores the response group, y the mobility, reduced along stitch bands.
// Both the surface and the inverted ink hull receive the same transform.
instance uniform vec3 drape_wool : instance_index(0) = vec3(0.0);
instance uniform vec3 drape_canvas : instance_index(1) = vec3(0.0);
instance uniform vec3 drape_cotton : instance_index(2) = vec3(0.0);
instance uniform vec3 drape_silk : instance_index(3) = vec3(0.0);
instance uniform vec3 drape_knit : instance_index(4) = vec3(0.0);

instance uniform vec2 drape_stride : instance_index(5) = vec2(0.0);

vec3 cloth_motion(vec2 weight, vec3 position) {
    int material = int(round(weight.x * 8.0));
    if (material == 0 || weight.y <= 0.0) { return vec3(0.0); }
    vec3 clearance = vec3(0.0);
    if (material == 6 || material == 7) {
        float side = (weight.x * 8.0 - float(material)) / 0.42;
        float forward = smoothstep(0.0, 0.74, side);
        float rear = smoothstep(0.0, 0.64, -side);
        float span = smoothstep(0.0, 0.65, weight.y);
        float lean = (forward * drape_stride.x - rear * drape_stride.y) * span;
        clearance.z = lean * (material == 6 ? 0.94 : 0.72);
        clearance.y = forward * span * drape_stride.x * drape_stride.x * 0.92;
        material = 1;
    }
    vec3 tip = material == 1 ? drape_wool :
        material == 2 ? drape_canvas :
        material == 3 ? drape_cotton :
        material == 4 ? drape_silk : drape_knit;
    float bend = weight.y * weight.y;
    float arc = dot(tip.xz, tip.xz) * bend;
    float yaw = tip.x * position.x * bend;
    return clearance + tip * mix(weight.y, bend, 0.38) + vec3(0.0, arc, yaw * 0.55);
}
