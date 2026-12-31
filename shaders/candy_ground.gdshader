shader_type spatial;
render_mode diffuse_burley;
// Position in metres keeps the biscuit joints aligned across platforms.
uniform vec4 base_color : source_color;
uniform bool chocolate=false;
uniform vec3 walker=vec3(999.0);
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
float hash21(vec2 p){
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
    vec2 i=floor(p), f=fract(p);
    vec2 u=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),u.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),u.x),u.y);
}
void fragment(){
    vec2 p=world_pos.xz;
    float density=length(fwidth(p));
    float broad=noise2(p*.21);
    float grain=(noise2(p*9.3)-.5)*(1.-smoothstep(.035,.145,density));
    float ridge=0.0;
    vec3 tint=base_color.rgb;
    if(chocolate){
        float swirls=sin(p.y*.78-TIME*.9+sin(p.x*3.1+TIME*.75)*1.25+broad*4.);
        ridge=.026*swirls+.008*grain;
        tint*=.78+.22*broad+.13*swirls;
        ROUGHNESS=.29;
    }else if(base_color.g>base_color.b){
        // Staggered honey wafers, rolled edges, baked dimples & raspberry trim.
        vec2 st=p/vec2(1.34,.92);
        st.x+=mod(floor(st.y),2.0)*.5;
        vec2 cell=abs(fract(st)-.5);
        float dist=length(max(cell-vec2(.412,.377),vec2(0.)));
        float edge=smoothstep(.056,.123,dist);
        float holes=1.-smoothstep(.10,.19,length(fract(st*vec2(5.,3.))-.5));
        float closeup=1.-smoothstep(.036,.16,density);
        float crust=edge*(1.-smoothstep(.14,.46,density));
        float glaze=hash21(floor(st));
        tint*=.79+.15*glaze+.115*broad+.10*grain-.26*crust-.16*holes*closeup;
        float border=abs(abs(p.x)-4.62);
        if(border<.23){
            vec3 ribbon=mix(vec3(.71,.21,.33),vec3(.97,.80,.62),smoothstep(.36,.64,sin(7.*p.y+4.*p.x)));
            tint=mix(tint,ribbon,(1.-smoothstep(.17,.23,border))*(1.-smoothstep(.06,.3,density)));
        }
        ridge=-.029*crust-.008*holes*closeup+.004*grain;
        ROUGHNESS=.78;
    }else{
        // A whipped-sugar field with subtle layers of berry and cream.
        float fold=sin(p.x*.62+sin(p.y*.37)*2.1+broad*4.4);
        tint=mix(vec3(.62,.27,.46),vec3(.96,.69,.79),.23+.46*broad+.16*fold);
        tint+=.08*grain;
        ridge=.038*fold+.012*grain;
        ROUGHNESS=.73;
    }
    float d=distance(walker.xz,p);
    float contact=1.-smoothstep(.1,.98,d);
    tint*=1.-.26*contact*(1.-smoothstep(.35,2.,abs(walker.y-world_pos.y)));
    ALBEDO=tint;
    // Camera-space bump gradient. No tangent-space assumptions on the BoxMesh.
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec3 s=cross(dy,NORMAL),t=cross(NORMAL,dx);
    float det=dot(dx,s);
    vec3 g=sign(det)*(dFdx(ridge)*s+dFdy(ridge)*t);
    NORMAL=normalize(max(abs(det),.0000001)*NORMAL-g);
}
