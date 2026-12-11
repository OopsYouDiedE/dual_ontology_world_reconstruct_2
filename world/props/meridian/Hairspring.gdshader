shader_type spatial;
render_mode cull_disabled;
// UV.x measures distance along the four turns, from collet to fixed stud.
uniform float balance_angle = 0.0;
void vertex() {
    float u = UV.x;
    float a = (1.0-u)*balance_angle;
    mat2 twist = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
    float breathe = 1.0 + (balance_angle/(8.0*PI))*sin(PI*u);
    float safe_breathe = max(breathe, 0.05);
    VERTEX.xy = twist * VERTEX.xy * breathe;
    // Compensate non-uniform XY breathe scale and radial breathing shear (d(breathe)/du) on the normal.
    float dbreathe_du = clamp((balance_angle * 0.125) * cos(PI * u), -0.5, 0.5);
    vec2 radial = length(VERTEX.xy) > 1e-5 ? normalize(VERTEX.xy) : vec2(1.0, 0.0);
    vec2 n_xy = (twist * NORMAL.xy) / safe_breathe;
    float n_z = NORMAL.z - dot(n_xy, radial) * dbreathe_du * 0.25;
    NORMAL = normalize(vec3(n_xy, n_z));
}
void fragment() {
    ALBEDO = vec3(.48,.58,.65);
    METALLIC = .66;
    ROUGHNESS = .32;
}
