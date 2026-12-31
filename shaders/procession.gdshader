shader_type spatial;
uniform sampler2D details : filter_linear_mipmap,repeat_enable;
uniform bool timber=false;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
    float n=texture(details,p*.059).r;
    float fine=texture(details,p*.29).r;
    float footprint=length(fwidth(p));
    float near_surface=1.-smoothstep(.05,.42,footprint);
    vec2 st=p/vec2(1.50,2.);
    if(timber){ st=p/vec2(.52,3.8);st.y+=floor(st.x)*.381; }
    vec2 gap=abs(fract(st)-.5);
    float joint=smoothstep(.48,.50,max(gap.x,gap.y))*near_surface;
    vec3 pigment;
    if(timber){
        float grain=sin(92.*p.x+8.*fine+2.7*sin(p.y*2.1))*max(1.-footprint*28.,0.);
        float board=fract(floor(st.x)*.37+floor(st.y)*.71);
        pigment=mix(vec3(.23,.12,.08),vec3(.67,.405,.21),.24+.32*n+.17*board+.17*fine+.076*grain);
        float aisle=abs(p.x);
        pigment=mix(pigment,vec3(.50,.093,.132)*(.88+.21*fine),1.-smoothstep(4.,4.05,aisle));
        if(abs(aisle-3.85)<.05 || abs(aisle-3.58)<.022) pigment=vec3(.94,.69,.31);
        ROUGHNESS=.62;
    }else{
        float veins=1.-smoothstep(.0,.13,abs(sin(p.x*.73+p.y*.85+3.*n+.32*fine)));
        pigment=mix(vec3(.51,.58,.67),vec3(.94,.86,.72),.29+.48*n+.12*fine-.32*veins);
        // Lapidary band in lapis blue, repeating golden lozenges between two fillets.
        float rim=abs(abs(p.x)-3.91);
        if(rim<.46){
            pigment=vec3(.117,.25,.446)*(.84+.18*fine);
            float diamond=abs(rim+abs(fract(p.y*.95)-.5)*.8-.29);
            float line=max(1.-smoothstep(.036,.065,diamond),smoothstep(.339,.374,rim));
            pigment=mix(pigment,vec3(.94,.676,.282),line);
            METALLIC=.28*line;
        }
        ROUGHNESS=.58+.16*fine;
    }
    ALBEDO=pigment*(1.-.30*joint);
}
