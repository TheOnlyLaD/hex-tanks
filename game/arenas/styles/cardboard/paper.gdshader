shader_type spatial;
#include "noise.gdshaderinc"
uniform vec4 col : source_color = vec4(1.);
uniform float glow = 0.;
uniform float kraft = 0.;
varying vec3 op;
void vertex(){ op=VERTEX; }
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(n,VIEW)<0.) n=-n;
	NORMAL=n; // every facet is flat, like folded paper
	float fib=vn(op*vec3(9.,40.,40.))*.5+vn(op*vec3(40.,9.,30.))*.5;
	vec3 a=col.rgb*(.88+.2*fib);
	// dry-brushed paint lets a little brown card through
	float dry=smoothstep(.66,.8,vn(op*vec3(3.,14.,3.)+5.));
	a=mix(a,vec3(.55,.36,.2),dry*.35*(1.-kraft));
	a*=mix(1.,.94+.08*step(.5,fract(op.x*5.+op.z*5.)),kraft);
	ALBEDO=a; ROUGHNESS=.95; SPECULAR=.15; EMISSION=col.rgb*glow;
}
