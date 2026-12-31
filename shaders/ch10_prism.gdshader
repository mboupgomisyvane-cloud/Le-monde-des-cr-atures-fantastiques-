shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying float phase;
void vertex() {
    phase=MODEL_MATRIX[3].x*.9+MODEL_MATRIX[3].z*.56;
}
void fragment() {
    vec3 tint=COLOR.rgb;
    float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
    float spark=pow(max(0.,sin(UV.y*8.-TIME*1.43+phase)),15.);
    float facets=.85+.15*cos(phase+UV.x*17.);
    float cool=.18+UV.y*.69+rim*.22;
    ALBEDO=tint*cool*facets+vec3(.07,.08,.14)*rim;
    EMISSION=tint*(.16*rim+.27*spark*UV.y+.16*UV.y*UV.y);
    ROUGHNESS=.23;
    METALLIC=.23;
}
