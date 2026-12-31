shader_type spatial;
// A shared mipmapped noise map replaces 24 fragment sine hashes.
uniform sampler2D details : filter_linear_mipmap,repeat_enable;
uniform int biome = 1;
varying vec3 wp;
varying vec3 ground_color;
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    ground_color=COLOR.rgb;
}
void fragment(){
    vec2 p=wp.xz;
    float blot=texture(details,p*.021).r;
    float vein=texture(details,vec2(p.y+p.x,-p.x+p.y)*.079).r;
    float grit=texture(details,p*.47).r;
    float detail=.72+.27*blot+.16*vein+.09*grit;
    float height=.11*blot+.044*vein+.01*grit;
    vec3 soil=ground_color;
    if(biome==5){
        float crest=sin(p.y*8.+p.x*2.7+6.*vein+blot*3.);
        crest*=1.-smoothstep(.08,.38,length(fwidth(p)));
        height+=.015*crest;
        detail+=.045*crest;
    }else if(biome==6){
        float rock=smoothstep(52.,94.,abs(p.x));
        soil=mix(soil,vec3(.29,.38,.50),rock*(1.-blot)*.62);
    }
    ALBEDO=soil*detail;
    ROUGHNESS=.88;
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec3 s=cross(dy,NORMAL),t=cross(NORMAL,dx);
    float det=dot(dx,s);
    vec3 g=sign(det)*(dFdx(height)*s+dFdy(height)*t);
    NORMAL=normalize(max(abs(det),.0000001)*NORMAL-g);
}
