shader_type spatial;
varying vec3 world_p;
float h(vec2 n){
	return fract(sin(dot(n,vec2(127.1,311.7)))*43758.5453123);
}
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float s=clamp(-world_p.z,0.,42.2);
	float shift=s<16.0 ? 2.05*s/16. : (s<=24. ? 2.05 : 2.05*(42.2-s)/18.2);
	float up=1.0*s+.0283968*max(0.,min(s,16.)-6.)+.0307764*max(0.,min(s,36.)-24.);
	float across=world_p.x-shift;
	vec2 p=vec2(across/.46,up/.26);
	float row=floor(p.y);
	p.x+=.5*mod(row,2.);
	vec2 uv=fract(p);
	float dx=min(uv.x,1.-uv.x)*.46;
	float dy=min(uv.y,1.-uv.y)*.26;
	float edge=min(dx,dy);
	float coverage=max(max(fwidth(p.x)*.46,fwidth(p.y)*.26),.0008);
	float joint=(1.-smoothstep(.006,.010+coverage,edge))*(1.-smoothstep(.013,.055,coverage));
	float stone=h(vec2(floor(p.x),row));
	float shoulder=smoothstep(1.455,1.472,abs(across))*(1.-smoothstep(1.52,1.54,abs(across)));
	vec3 face=mix(vec3(.43,.436,.435),vec3(.52,.529,.507),stone);
	ALBEDO=mix(mix(face,vec3(.30,.31,.307),joint*.69),vec3(.32,.333,.33),shoulder*.36);
	ROUGHNESS=mix(.92,.98,joint);
}
