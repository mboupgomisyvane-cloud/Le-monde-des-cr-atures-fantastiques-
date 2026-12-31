shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 world;
uniform float dawn : hint_range(0.,1.)=0.0;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hash21(vec2 p){
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
float noise(vec2 p){
    vec2 f=fract(p);
    vec2 i=floor(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.,1.)),f.x),f.y);
}
float stripe(float d,float w){
    float px=clamp(fwidth(d),.005,.15);
    return (1.-smoothstep(w,w+px,abs(d)))*min(1.0,2.*w/px);
}
void fragment(){
    vec2 p=world.xz;
    float vein=noise(p*.71)+.36*noise(p*2.43)+.11*noise(p*7.52);
    float n=noise(p*.115+vein*.12);
    float cracks=pow(max(0.,1.-abs(n-.48)*17.),3.);
    vec2 tile=vec2(p.x+p.y,p.y-p.x)*.35;
    vec2 edges=abs(fract(tile)-.5);
    float seams=stripe(.5-max(edges.x,edges.y),.0045);
    float detail=hash21(floor(tile))*.14+vein*.17;
    vec3 rock=mix(vec3(.035,.06,.134),vec3(.23,.36,.52),n*.62+detail);
    float r=length(p+vec2(0.,49.));
    float road=1.-smoothstep(3.6,3.8,abs(p.x));
    float arena=1.-smoothstep(12.,12.2,r);
    vec3 tile_color=mix(vec3(.092,.17,.265),vec3(.40,.50,.61),detail+.18);
    vec3 color=mix(rock,tile_color,max(road,arena)*.8);
    color+=cracks*vec3(.083,.16,.18);
    color*=1.-seams*.46;
    float border=(stripe(abs(p.x)-3.60,.045)+stripe(abs(p.x)-3.32,.014))*(1.-arena);
    float a=atan(p.y+49.,p.x+.0001);
    float compass=stripe(r-12.,.08)+stripe(r-11.56,.024)+stripe(r-5.8,.05)+stripe(r-9.-1.9*cos(a*8.),.038);
    float golden=clamp(border+compass,0.,1.);
    float pool=distance(p,vec2(14.,11.));
    float water=1.-smoothstep(4.5,4.7,pool+.4*n);
    vec3 tide=vec3(.027,.25,.32)+vec3(.055,.24,.31)*(.5+.5*cos(pool*8.-TIME*1.8+vein*1.4));
    color=mix(color,tide,water);
    ALBEDO=mix(color,vec3(.96,.64,.20),golden);
    ROUGHNESS=clamp(.65-.24*vein-.19*water,.18,.72);
    METALLIC=.19+.36*golden;
    EMISSION=golden*vec3(.22,.115,.033)+(.12+dawn*.21)*water*tide;
}
