shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 outer_color : source_color;
uniform vec4 inner_color : source_color;
uniform vec4 pants_color : source_color;
uniform vec4 boot_color : source_color;
uniform vec4 accent_color : source_color;
uniform sampler2D photo_detail : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_photo_detail=false;
uniform sampler2D costume_reference : source_color, filter_linear_mipmap;
uniform int region;
uniform int style;
float band(float x,float w){return 1.0-smoothstep(w,w+.003,abs(x));}
float rect(vec2 p,vec2 c,vec2 s){vec2 d=abs(p-c)-s;return 1.0-smoothstep(0.0,.003,max(d.x,d.y));}
void fragment(){
    vec2 p=UV2;
    float x=abs(p.x), y=p.y;
    float front=smoothstep(.45,.57,COLOR.r);
    vec3 base=outer_color.rgb;
    float rough=.82;
    float metal=0.0;
    float fold=sin(p.y*75.0+sin(p.x*55.0)*1.3);
    float detail=1.0+.025*fold;
    if(has_photo_detail){vec3 tex=texture(photo_detail,UV).rgb;float lum=dot(tex,vec3(.2126,.7152,.0722));float gain=region==3||region==2 ? 1.8:3.5;detail*=clamp(.78+sqrt(lum)*gain*.22,.72,1.15);}
    if(region==0){
        float open=style==2? .036+max(0.0,y-1.25)*.21 : (style==6||style==7? .052 : .025);
        if(style==4||style==3||style==5) open=.009;
        base=mix(base,inner_color.rgb,front*(1.0-smoothstep(open,open+.005,x)));
        float zipper=front*band(x-open,.002)*step(.97,y)*step(y,1.43);
        base=mix(base,accent_color.rgb,zipper*.75);
        float hem=band(y-1.005,.006);
        if(style==2){hem=band(y-.94,.006);rough=.65;}
        if(style==1){rough=.53;}
        if(style==7){rough=.63;hem=band(y-1.00,.024);}
        base=mix(base,accent_color.rgb,hem*.43);
        float pocket=front*rect(vec2(x,y),vec2(.115,1.282),vec2(.058,.034));
        float bottom=front*rect(vec2(x,y),vec2(.129,1.095),vec2(.048,.038));
        float flap=front*band(y-1.31,.004)*rect(vec2(x,y),vec2(.115,1.31),vec2(.061,.012));
        if(style==0||style==3||style==6){base=mix(base,base*.69,pocket*.61+bottom*.33);base=mix(base,accent_color.rgb,flap*.7);}
        if(style==1||style==7||style==8){base=mix(base,base*.48,bottom*.8);}
        if(style==2){
            float lapel=front*band(x-(.055+max(0.0,y-1.20)*.42),.016)*step(1.18,y)*step(y,1.48);
            base=mix(base,base*1.35,lapel);
            float buckle=front*rect(vec2(x,y),vec2(.118,1.05),vec2(.034,.009));
            base=mix(base,accent_color.rgb,buckle);
        }
        if(style==3||style==4){
            float buttons=front*step(x,.009)*band(mod(y-.99,.082)-.041,.009);
            base=mix(base,accent_color.rgb,buttons);
        }
        if(style==4){
            float wrap=front*band(y-(1.42-.43*x),.038)*step(x,.19);
            base=mix(base,accent_color.rgb,wrap);
        }
        if(style==5){
            float breast=front*rect(vec2(x,y),vec2(.080,1.28),vec2(.15,.16));
            float engraving=front*band(y-(1.17+.59*x),.006)+front*band(y-(1.33-.58*x),.004)+front*band(x,.004);
            base=mix(base,inner_color.rgb*.77,breast);
            base=mix(base,accent_color.rgb,clamp(engraving*breast*1.5,0.0,1.0));
            metal=.42*breast; rough=.46;
        }
        if(style==7){
            vec2 d=p-vec2(-.115,1.335);
            float emblem=front*(1.0-smoothstep(.025,.027,length(d)))*smoothstep(.013,.015,length(d));
            base=mix(base,accent_color.rgb,emblem);
            base=mix(base,inner_color.rgb,band(y-1.00,.013)*.80);
        }
        if(style==8||style==9){base=mix(base,accent_color.rgb,front*band(x-.14,.008)*step(1.07,y)*step(y,1.42));}
    }else if(region==1||region==5){
        if(style==7)base=inner_color.rgb;
        if(style==5)base=mix(outer_color.rgb,inner_color.rgb,.5);
        if(style==4||style==0)rough=.86;
        if(style==2)rough=.63;
        float cuff=band(y-1.006,.030);
        base=mix(base,style==7?accent_color.rgb:base*.61,cuff);
        if(style==5){
            float bracer=1.0-smoothstep(1.16,1.175,y);
            base=mix(base,accent_color.rgb*.73,bracer);
            metal=.45*bracer;
        }
        if(style==3)base=mix(base,accent_color.rgb,band(y-1.033,.007));
    }else if(region==2){
        base=pants_color.rgb;
        float belt=band(y-.934,.023);
        base=mix(base,boot_color.rgb*.72,belt);
        float buckle=front*rect(vec2(x,y),vec2(0.,.925),vec2(.032,.015));
        base=mix(base,accent_color.rgb,buckle);
        metal=.4*buckle;
    }else if(region==3){
        base=pants_color.rgb;
        float seam=band(x-.175,.003);
        base*=1.0-seam*.16;
        if(style==0||style==4||style==6){
            float pocket=front*rect(vec2(x,y),vec2(.12,.67),vec2(.061,.085));
            base=mix(base,base*.69,pocket*.65);
            base=mix(base,accent_color.rgb,front*rect(vec2(x,y),vec2(.12,.745),vec2(.058,.004))*.45);
        }
    }else{
        base=boot_color.rgb;
        rough=.55;
        float sole=1.0-smoothstep(.04,.055,y);
        base=mix(base,base*.44,sole);
        float laces=front*band(mod(y,.025)-.0125,.002)*band(x-.15,.035);
        base=mix(base,accent_color.rgb*.56,laces*.44);
    }
    if(style==10){
        vec3 denim=pants_color.rgb;
        vec3 red=outer_color.rgb;
        float vertical=step(.49,fract(p.x*18.0));
        float horizontal=step(.49,fract(p.y*18.0));
        vec3 plaid=mix(red,inner_color.rgb,(vertical+horizontal)*.34);
        plaid*=.9+.10*band(mod(p.y,.056)-.028,.002);
        if(region==0){
            float bib=front*rect(vec2(p.x,p.y),vec2(0.,1.16),vec2(.132,.157));
            float straps=front*band(x-.095,.029)*step(1.22,y);
            base=mix(plaid,denim,clamp(bib+straps,0.,1.));
            base=mix(base,accent_color.rgb,front*rect(vec2(x,y),vec2(.095,1.30),vec2(.010,.012)));
            base=mix(base,denim*.64,front*rect(vec2(p.x,y),vec2(0.,1.15),vec2(.067,.041))*.55);
        }else if(region==1||region==5){base=plaid;}
        else if(region==2||region==3){base=denim;}
        else{base=boot_color.rgb;}
        rough=.9; metal=0.;
    }
    // The provided front reference is projected onto the rest-pose garment only.
    // Back and sides use the original fabric and physically based procedural finish.
    if(style<8){
        float cx=192.0+384.0*float(style%4);
        float bottom=637.0+711.0*float(style/4);
        float scale_x=region==5? 345.0: 360.0;
        vec2 ref_pixel=vec2(cx+p.x*scale_x,bottom-y*335.0);
        // Keep the print clear of the reference silhouette at collar, cuffs and outer edges.
        float mask=front;
        if(region==0)mask*=smoothstep(.0,.025,1.49-y)*(1.0-smoothstep(.175,.22,x));
        if(region==1||region==5)mask*=smoothstep(.975,1.025,y)*(1.0-smoothstep(.31,.35,x));
        if(region==3)mask*=smoothstep(.005,.04,x)*(1.0-smoothstep(.18,.22,x));
        if(region==2)mask*=.5;
        if(region==4)mask*=.75;
        vec3 ref_col=texture(costume_reference,ref_pixel/vec2(1536.0,1421.0)).rgb;
        // Blend rather than overwrite at curved edges; avoid the gray studio background.
        float ref_chroma=max(max(ref_col.r,ref_col.g),ref_col.b)-min(min(ref_col.r,ref_col.g),ref_col.b);
        float neutral_diff=abs(dot(ref_col,vec3(.2126,.7152,.0722))-.037);
        float valid=smoothstep(.008,.025,max(ref_chroma,neutral_diff));
        base=mix(base*detail,ref_col*1.16,clamp(mask*valid*.82,0.0,.82));
        detail=1.0;
    }
    ALBEDO=max(vec3(.006),base*detail);
    ROUGHNESS=rough;
    METALLIC=metal;
}
