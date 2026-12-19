shader_type spatial;
varying vec3 world_p;
float h(vec2 n){
	vec3 a=fract(n.xyx*vec3(0.1031,0.1099,0.13787));
	a+=dot(a,a.yzx+21.3);
	return fract((a.x+a.y)*a.z);
}
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float s=clamp(-world_p.z,0.,42.2);
	float shift=s<16.0 ? 2.05*s/16. : (s<=24. ? 2.05 : 2.05*(42.2-s)/18.2);
	float up=1.0*s+.0283968*max(0.,min(s,16.)-6.)+.0307764*max(0.,min(s,36.)-24.);
	float across=world_p.x-shift;
	float course=up/.28;
	float row=floor(course);
	float split_patch=(1.-step(.49,abs(across+.20)))*step(6.8,s)*(1.-step(7.38,s));
	float row_hash=h(vec2(row,17.));
	float pitch=mix(.45,.55,row_hash);
	float sweep=.43*mod(row,2.)+(row_hash-.5)*.13;
	vec2 p=vec2(across/pitch+sweep,course);
	vec2 uv=fract(p);
	float dx=min(uv.x,1.-uv.x)*pitch;
	float dy=min(uv.y,1.-uv.y)*.28;
	float edge=min(dx,dy);
	float coverage=max(max(fwidth(across),fwidth(up)),.0008);
	float joint=(1.-smoothstep(.0035,.006+coverage,edge))*(1.-smoothstep(.010,.04,coverage));
	float hand_joint=(1.-smoothstep(.004,.007+coverage,abs(across+.205)))*split_patch;
	joint=max(joint,hand_joint*.64);
	float stone=h(vec2(floor(p.x),row));
	float shoulder=smoothstep(1.455,1.472,abs(across))*(1.-smoothstep(1.52,1.54,abs(across)));
	float mid=.006*sin(up*2.2+across*3.1)+.0035*sin(across*7.8-up*2.6);
	vec3 face=mix(vec3(.427,.420,.399),vec3(.467,.461,.438),stone)+mid-.014*split_patch;
	ALBEDO=mix(mix(face,vec3(.331,.329,.311),joint*.53),vec3(.322,.329,.314),shoulder*.25);
	ROUGHNESS=mix(.92,.98,joint);
}
