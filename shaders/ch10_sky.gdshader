shader_type sky;
uniform float dawn : hint_range(0.0,1.0) = 0.0;

float hash21(vec2 p) {
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
void sky() {
    vec3 d=EYEDIR;
    float h=max(0.0,d.y);
    vec3 horizon=mix(vec3(.48,.37,.69),vec3(.97,.64,.44),dawn);
    vec3 zenith=mix(vec3(.019,.032,.125),vec3(.095,.22,.46),dawn);
    vec3 c=mix(horizon,zenith,smoothstep(-.05,.51,h));
    vec2 p=d.xz/(h+.16);
    float t=.18*TIME;
    float wave=.3*sin(p.x*1.72+t)+.28*cos(p.y*2.5+t)+sin(p.x+2.3*p.y+t*.7);
    float band=exp(-abs(wave)*2.1)*smoothstep(.0,.28,h);
    c+=mix(vec3(.11,.59,.65),vec3(.44,.16,.85),.5+.5*sin(p.x*1.5+p.y))*
        band*(.68+.21*cos(91.*wave+t))*(1.0-dawn*.57);
    vec2 st=p*78.;
    float ps=hash21(floor(st));
    float star=smoothstep(.958,1.,ps)*(1.-smoothstep(.01,.17,length(fract(st)-.5)));
    c+=star*(.70+.3*sin(ps*234.1+TIME))*smoothstep(.10,.45,h);
    float md=distance(d,normalize(vec3(.38,.47,-1.0)));
    vec3 halo=mix(vec3(.75,.90,1.),vec3(1.,.79,.57),dawn);
    c+=halo*(.48*exp(-md*8.)+.77*(1.-smoothstep(.079,.081,md)));
    COLOR=c;
}
