shader_type spatial;
render_mode diffuse_burley;
uniform vec4 base_color : source_color;
uniform bool chocolate=false;
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);}
void fragment(){
 vec2 p=world_pos.xz;
 float broad=noise2(p*.13);
 float micro=noise2(p*4.3);
 float swirl=sin(p.x*.44+p.y*.19+2.7*noise2(p*.22));
 if(chocolate){swirl=sin(p.y*.45-TIME*1.1+sin(p.x*.45)*1.3);ROUGHNESS=.42;}
 else {ROUGHNESS=.88;}
 ALBEDO=base_color.rgb*(.86+.15*broad+.07*micro+.035*swirl);
}
