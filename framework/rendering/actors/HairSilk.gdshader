shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, alpha_to_coverage;
#include "res://framework/rendering/actors/HairLight.gdshaderinc"

void fragment() {
    vec4 texel = texture(paint,UV);
    vec2 pixels = UV * vec2(textureSize(paint,0));
    // Ease the threshold as the footprint grows. Keep holes in the veil
    // while the single threads approach subpixel width.
    float far_weight = smoothstep(6.0,44.0,length(fwidth(pixels)));
    float cutoff = mix(0.50,0.31,far_weight);
    ALPHA = clamp((texel.a-cutoff)/max(fwidth(texel.a),0.0001)+0.5,0.0,1.0);
    ALPHA_SCISSOR_THRESHOLD = 0.5;
    ALPHA_ANTIALIASING_EDGE = 0.36;
    ALPHA_TEXTURE_COORDINATE = pixels;
    ALBEDO = hair_color(NORMAL, BINORMAL, VIEW, texel.rgb, COLOR.rgb, UV2);
}
