extends RefCounted
## Everything that makes surfaces look real: the baked textures, and the shaders that wrap them around any shape.
const Web = preload("res://scripts/web.gd")
static var _tex := {}
static var _mats := {}
static var _on := false
static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var i := Image.new(); var e := i.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/tex/%s.webp" % n)); if e != OK: push_error("missing texture " + n); i = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		i.generate_mipmaps(); _tex[n] = ImageTexture.create_from_image(i)
	return _tex[n]
static func start() -> void:
	if _on: return
	_on = true
	for k in ["snow", "wet"]: RenderingServer.global_shader_parameter_add(k, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
static func weather(snow: float, wet: float) -> void: RenderingServer.global_shader_parameter_set("snow", snow); RenderingServer.global_shader_parameter_set("wet", wet)
## Wraps a texture round a shape from three sides. Boards and pipes instead follow the longest side of the shape.
const SURF := "shader_type spatial;
uniform sampler2D ta:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D tn:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint:source_color=vec4(1.0);uniform float per=2.0;uniform float metal=0.0;uniform float rough=1.0;uniform float bump=1.0;uniform float along=0.0;uniform float grime=0.0;uniform float glow=0.0;uniform float cover=1.0;uniform float keep=1.0;uniform float plain=0.0;uniform vec3 ribs=vec3(0.0);
global uniform float snow;global uniform float wet;varying vec3 P;varying vec3 N;varying vec3 W;varying vec3 T;varying float id;
void vertex(){vec3 s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));vec3 o=MODEL_MATRIX[3].xyz;id=fract(sin(dot(floor(o*8.0+.5),vec3(12.9898,78.233,37.719)))*43758.5453);P=mix((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,VERTEX*s+id*7.0,keep);N=mix(normalize(mat3(MODEL_MATRIX)*NORMAL),NORMAL,keep);W=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;T=normalize(mat3(MODEL_MATRIX)*TANGENT);}
void fragment(){vec3 col;vec4 nr;vec3 wn;mat3 inv=transpose(mat3(VIEW_MATRIX));vec3 gn=normalize(inv*NORMAL);
if(along>.5){vec2 uv=UV/per+vec2(id*3.7,id*9.1);col=texture(ta,uv).rgb;nr=texture(tn,uv);vec3 t=normalize(T-gn*dot(T,gn));vec3 b=cross(gn,t);vec2 d=(nr.xy*2.0-1.0)*bump;wn=normalize(gn+t*d.x+b*d.y);}
else{vec3 n=normalize(N);vec3 w=pow(abs(n),vec3(5.0));w/=w.x+w.y+w.z;vec3 q=P/per;vec4 nx=texture(tn,q.zy),ny=texture(tn,q.xz),nz=texture(tn,q.xy);col=texture(ta,q.zy).rgb*w.x+texture(ta,q.xz).rgb*w.y+texture(ta,q.xy).rgb*w.z;nr=nx*w.x+ny*w.y+nz*w.z;vec3 d=(vec3(0.0,nx.y,nx.x)*2.0-vec3(0.0,1.0,1.0))*w.x+(vec3(ny.x,0.0,ny.y)*2.0-vec3(1.0,0.0,1.0))*w.y+(vec3(nz.x,nz.y,0.0)*2.0-vec3(1.0,1.0,0.0))*w.z;if(keep>.5)wn=normalize(gn+(inv*(MODEL_NORMAL_MATRIX*d))*bump*0.0+d*bump);else wn=normalize(gn+d*bump);}
col=mix(col,vec3(.78),plain)*tint.rgb;float rl=length(ribs);if(rl>0.0){float c=dot(P,ribs);wn=normalize(wn+(inv*(MODEL_NORMAL_MATRIX*(ribs/rl)))*cos(c)*.55);col*=.80+.20*sin(c);}float g=grime*smoothstep(.55,.0,W.y+nr.a*.3-.15);col=mix(col,vec3(.115,.085,.055),clamp(g,0.0,.85));float up=clamp(wn.y,0.0,1.0);float s=snow*cover*smoothstep(.45,.85,up)*smoothstep(.0,.5,snow*1.5-nr.a*.5);col=mix(col,vec3(.80,.84,.90),s*.95);
ALBEDO=col*(1.0-.22*wet*up*(1.0-metal));ROUGHNESS=mix(clamp(nr.b*rough,.06,1.0),.35,wet*up*.5*(1.0-s));METALLIC=metal*(1.0-g)*(1.0-s);SPECULAR=.4;AO=mix(.75,1.0,smoothstep(.2,.6,nr.a));AO_LIGHT_AFFECT=.25;NORMAL=normalize((VIEW_MATRIX*vec4(wn,0.0)).xyz);EMISSION=col*glow;}"
static func _shader(k: String, code: String) -> Shader:
	if not _mats.has("s_" + k): var s := Shader.new(); Web.shade(s, code); _mats["s_" + k] = s
	return _mats["s_" + k]
## kind: name of a baked texture. set: any of the uniforms above.
static func surf(kind: String, tint := Color.WHITE, set := {}) -> ShaderMaterial:
	var key := "%s%s%s" % [kind, tint.to_html(), set]
	if not _mats.has(key):
		start(); var m := ShaderMaterial.new(); m.shader = _shader("surf", SURF); m.set_shader_parameter("ta", tex(kind + "_a")); m.set_shader_parameter("tn", tex(kind + "_n")); m.set_shader_parameter("tint", tint)
		for k in set: m.set_shader_parameter(k, set[k])
		_mats[key] = m
	return _mats[key]
## The usual ones.
static func wood(tint := Color.WHITE) -> ShaderMaterial: return surf("planks", tint, {"along": 1.0, "per": 1.0, "grime": 0.35, "bump": 0.8})
static func steel(tint := Color.WHITE) -> ShaderMaterial: return surf("steel", tint, {"metal": 0.75, "per": 1.4, "bump": 0.5, "grime": 0.3})
static func paint(c: Color, rough := 1.0) -> ShaderMaterial: return surf("paint", c, {"per": 1.7, "bump": 0.4, "rough": rough, "grime": 0.25})
## Smooth factory paint and new steel, for modern buildings.
static func clean(c: Color, set := {}) -> ShaderMaterial: var q := {"per": 1.7, "bump": 0.06, "plain": 0.93, "grime": 0.10, "rough": 0.8}; q.merge(set, true); return surf("paint", c, q)
static func galv(c := Color("b4bcbf")) -> ShaderMaterial: return surf("steel", c, {"metal": 0.7, "per": 1.4, "bump": 0.2, "plain": 0.72, "grime": 0.08})
static func concrete(tint := Color.WHITE, grime := 0.6) -> ShaderMaterial: return surf("concrete", tint, {"per": 2.6, "keep": 0.0, "grime": grime})
## Toy colours turned into the colours of real things.
static func real(c: Color) -> Color: return Color.from_hsv(c.h, c.s * 0.72, c.v * 0.84, c.a)
static func sheet(tint := Color.WHITE, way := Vector3(1, 0, 0)) -> ShaderMaterial: return surf("steel", tint, {"metal": 0.45, "per": 2.4, "bump": 0.3, "ribs": way * 52.0, "rough": 1.2})

# ---------------------------------------------------------------- living things
## Pigs are one skin, bent by the graphics card: legs, knees, head, ears and tail all move by the numbers in the instance uniforms.
const PIG := "shader_type spatial;render_mode specular_schlick_ggx;
uniform sampler2D ta:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D tn:filter_linear_mipmap_anisotropic,repeat_enable;uniform float hair=0.3;uniform float len=1.0;uniform float wide=1.0;uniform vec4 nose:source_color=vec4(.7,.4,.38,1.0);
instance uniform vec4 leg=vec4(0.0);instance uniform vec4 knee=vec4(0.0);instance uniform vec4 head=vec4(0.0,0.0,1.0,0.0);instance uniform vec4 body=vec4(1.0,1.0,1.0,0.0);instance uniform vec4 skin=vec4(0.0,0.3,0.0,0.0);
varying vec3 P;varying vec3 N;varying float part;
mat3 rx(float a){float c=cos(a),s=sin(a);return mat3(vec3(1,0,0),vec3(0,c,s),vec3(0,-s,c));}
mat3 ry(float a){float c=cos(a),s=sin(a);return mat3(vec3(c,0,-s),vec3(0,1,0),vec3(s,0,c));}
mat3 rz(float a){float c=cos(a),s=sin(a);return mat3(vec3(c,s,0),vec3(-s,c,0),vec3(0,0,1));}
void vertex(){P=VERTEX;N=NORMAL;part=CUSTOM1.z;vec3 v=VERTEX,n=NORMAL;int i=int(CUSTOM0.x+.5);float w=CUSTOM0.y,k=CUSTOM0.z,h=CUSTOM0.w;
float t=1.0-w;v.x*=mix(1.0,body.x,t*(1.0-h));v.y=mix(v.y,.42+(v.y-.42)*body.y,t*(1.0-h));v.z*=mix(1.0,body.z,t*(1.0-h));
if(w>0.0){bool f=i<2;vec3 kp=f?vec3(0,.135,.262*len):vec3(0,.155,-.410*len);vec3 hp=f?vec3(0,.36,.265*len):vec3(0,.40,-.355*len);float ka=knee[i]*k*w;v=kp+rx(ka)*(v-kp)*vec3(1.0);n=rx(ka)*n;float a=leg[i]*w;v=hp+rx(a)*(v-hp);n=rx(a)*n;}
if(h>0.0){vec3 hp=vec3(0,.50,.40*len);float e=CUSTOM1.y;v.x+=sign(v.x)*e*head.w*.05;v.y+=e*head.w*.07;mat3 m=ry(head.y*h)*rx(head.x*h);v=hp+m*((v-hp)*mix(1.0,head.z,h));n=m*n;}
if(CUSTOM1.x>0.0){vec3 tp=vec3(0,.555,-.52*len);mat3 m=rz(body.w*CUSTOM1.x);v=tp+m*(v-tp)*(1.0+skin.w);n=m*n;}
VERTEX=v;NORMAL=n;}
float hh(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float vn(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(mix(hh(i),hh(i+vec3(1,0,0)),f.x),mix(hh(i+vec3(0,1,0)),hh(i+vec3(1,1,0)),f.x),f.y),mix(mix(hh(i+vec3(0,0,1)),hh(i+vec3(1,0,1)),f.x),mix(hh(i+vec3(0,1,1)),hh(i+vec3(1,1,1)),f.x),f.y),f.z);}
void fragment(){vec3 n=normalize(N);vec3 w=pow(abs(n),vec3(4.0));w/=w.x+w.y+w.z;vec3 q=P/.55+skin.z;vec4 nx=texture(tn,q.zy),ny=texture(tn,q.zx),nz=texture(tn,q.xy);vec3 tx=texture(ta,q.zy).rgb*w.x+texture(ta,q.zx).rgb*w.y+texture(ta,q.xy).rgb*w.z;vec4 nr=nx*w.x+ny*w.y+nz*w.z;
vec3 col=COLOR.rgb*mix(vec3(1.0),tx*1.28,.55+.35*hair);float r=mix(.62,.80,hair);float bumpy=.35+.55*hair;
float big=texture(ta,P.zy/2.3+skin.z).r;float bg=texture(tn,P.zy/2.3+skin.z).a;float fl=texture(tn,P.zx/1.4-skin.z).a;float d=skin.y*(smoothstep(.40,.05,P.y+(bg-.5)*.30)*1.25+smoothstep(.45,.80,bg*.6+fl*.5)*.55);
float hoof=smoothstep(.35,.75,-part);col=mix(col,vec3(.075,.058,.048)*(.7+.6*tx.r),hoof);float sn=smoothstep(.2,.8,part)*step(part,1.5);col=mix(col,COLOR.rgb*(.85+.3*tx.r),sn);r=mix(r,.36,sn);
float ear=step(3.5,part);float trunk=1.0-clamp(abs(part),0.0,1.0);
float lite=smoothstep(.02,.28,dot(COLOR.rgb,vec3(.3,.6,.1)));
if(skin.x>.5&&skin.x<1.5){vec3 blue=mix(vec3(.018,.022,.075),vec3(.150,.120,.300),lite)*(.7+.6*tx.r);col=mix(col,blue,ear*.88);col=mix(col,blue,sn*.45);}
else if(skin.x>1.5&&skin.x<2.5){float ang=atan(abs(P.x),P.y-.40);vec2 s=vec2(P.z,ang*.19)/.060;vec2 g=vec2(s.x+s.y,s.x-s.y)*.5+floor(skin.z*9.0);vec2 ce=floor(g);vec2 fr=abs(fract(g)-.5);float ra=fract(sin(dot(ce,vec2(12.9,78.2)))*43758.5);float half_w=.22+.20*fract(ra*7.0);float m=max(fr.x,fr.y);float dm=smoothstep(half_w,half_w-.09,m)*step(.52,ra)*trunk*smoothstep(.27,.34,P.y)*smoothstep(2.1,1.8,ang)*smoothstep(.50,.40,P.z);vec3 red=mix(vec3(.085,.014,.012),vec3(.50,.115,.105),lite)*mix(.72,1.0,smoothstep(half_w-.02,half_w-.16,m));col=mix(col,red*(.6+.7*tx.r),dm*.80);r=mix(r,.50,dm);col=mix(col,col*vec3(1.05,.72,.70),ear*.6);}
else if(skin.x>2.5&&skin.x<3.5){float low=smoothstep(.46,.24,P.y+(vn(P*8.0)-.5)*.20);float rear=smoothstep(-.32,-.50,P.z+(vn(P*9.0+3.0)-.5)*.20);float blot=smoothstep(.54,.68,vn(P*11.0+skin.z*9.0)*.65+vn(P*25.0)*.35);float m=clamp(max(max(low,rear*.8),blot*.7)*trunk+ear*.95+sn*.6,0.0,1.0);col=mix(col,mix(vec3(.070,.009,.018),vec3(.310,.050,.095),lite)*(.6+.7*tx.r),m*.78);}
else if(skin.x>3.5&&skin.x<4.5){float rear=smoothstep(-.24,-.44,P.z)*smoothstep(.66,.34,P.y+(vn(P*10.0)-.5)*.30);col=mix(col,mix(vec3(.030,.011,.006),vec3(.105,.034,.018),lite)*(.7+.6*tx.r),clamp(rear*1.2,0.0,.93));r=mix(r,.36,rear);}
else if(skin.x>4.5&&skin.x<5.5){float g=dot(col,vec3(.35,.45,.20));vec3 wan=vec3(g*1.12+.02,g*1.10+.02,g*1.02+.015);float rib=trunk*smoothstep(.30,.42,P.y)*smoothstep(.62,.50,P.y)*smoothstep(-.34,-.18,P.z)*smoothstep(.22,.10,P.z)*smoothstep(.30,.75,sin(P.z*95.0)*.5+.5);col=mix(col,wan,.72);col*=1.0-.22*rib;}
else if(skin.x>5.5&&skin.x<6.5){float b1=smoothstep(.58,.70,vn(P*34.0+skin.z*7.0));float cor=smoothstep(.10,.26,-part)*(1.0-smoothstep(.40,.62,-part));col=mix(col,mix(vec3(.16,.035,.030),vec3(.56,.17,.15),lite),clamp(sn*.75+cor*.95,0.0,.95));col=mix(col,vec3(.80,.66,.58),clamp(b1*(sn+cor),0.0,.85));}
else if(skin.x>6.5&&skin.x<7.5){float pa=smoothstep(.50,.66,vn(P*9.0+skin.z*11.0)*.6+vn(P*27.0)*.4);float cr=smoothstep(.55,.72,vn(P*46.0));float m=clamp(pa*trunk*smoothstep(.24,.34,P.y)+ear*.8,0.0,1.0);col=mix(col,mix(vec3(.090,.030,.020),vec3(.52,.21,.17),lite)*(.75+.5*tx.r),m*.62);col=mix(col,vec3(.34,.28,.22)*(.7+.6*tx.r),m*cr*.55);r=mix(r,.92,m);}
d*=1.0-.7*sn;bumpy*=1.0-.6*sn;
if(part>2.5&&part<3.5){col=vec3(.012,.009,.008);r=.06;d=0.0;bumpy=0.0;}
col=mix(col,vec3(.105,.074,.047)*(.7+.6*tx.r),clamp(d,0.0,.9));
ALBEDO=col*mix(.45,1.0,COLOR.a);AO=COLOR.a;AO_LIGHT_AFFECT=.35;ROUGHNESS=clamp(r+(nr.b-.7)*.3,.05,1.0);SPECULAR=.42;vec2 b=(nr.xy*2.0-1.0)*bumpy;vec3 vt=normalize(cross(NORMAL,vec3(0,1,0)));NORMAL=normalize(NORMAL+vt*b.x+cross(vt,NORMAL)*b.y);
float thin=part>3.5?1.0:.25;LIGHT_VERTEX+=normalize(mat3(VIEW_MATRIX)*vec3(0,1,0))*mix(.012,.05,step(3.5,part));BACKLIGHT=col*vec3(.9,.35,.25)*thin*.55;RIM=.18*hair;RIM_TINT=.7;}"
static func pig(breed: String, k: Dictionary) -> ShaderMaterial:
	if not _mats.has("pig_" + breed):
		start(); var m := ShaderMaterial.new(); m.shader = _shader("pig", PIG); m.set_shader_parameter("ta", tex("hide_a")); m.set_shader_parameter("tn", tex("hide_n")); m.set_shader_parameter("hair", k.fur); m.set_shader_parameter("len", k.long); m.set_shader_parameter("wide", k.wide); m.set_shader_parameter("nose", k.nose); _mats["pig_" + breed] = m
	return _mats["pig_" + breed]
## People work the same way. COLOR says how much of a point is shirt, trousers, skin and boot.
const HUMAN := "shader_type spatial;
uniform sampler2D ta:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D tn:filter_linear_mipmap_anisotropic,repeat_enable;
instance uniform vec4 leg=vec4(0.0);instance uniform vec4 arm=vec4(0.0);instance uniform vec4 bend=vec4(0.0);instance uniform vec4 shirt:source_color=vec4(.3,.35,.42,1.0);instance uniform vec4 pants:source_color=vec4(.16,.18,.22,1.0);instance uniform vec4 face:source_color=vec4(.76,.55,.42,1.0);instance uniform vec4 boot:source_color=vec4(.09,.10,.09,1.0);
varying vec3 P;varying vec3 N;varying vec2 X;
mat3 rx(float a){float c=cos(a),s=sin(a);return mat3(vec3(1,0,0),vec3(0,c,s),vec3(0,-s,c));}
mat3 ry(float a){float c=cos(a),s=sin(a);return mat3(vec3(c,0,-s),vec3(0,1,0),vec3(s,0,c));}
mat3 rz(float a){float c=cos(a),s=sin(a);return mat3(vec3(c,s,0),vec3(-s,c,0),vec3(0,0,1));}
void vertex(){P=VERTEX;N=NORMAL;X=CUSTOM1.yz;vec3 v=VERTEX,n=NORMAL;float sd=v.x<0.0?0.0:1.0;float sx=sd*2.0-1.0;int i=int(sd);float a=CUSTOM0.x,e=CUSTOM0.y,l=CUSTOM0.z,k=CUSTOM0.w;
if(l>0.0){vec3 kp=vec3(0,.34,0);mat3 m=rx(leg[2+i]*k*l);v=kp+m*(v-kp);n=m*n;vec3 hp=vec3(0,.62,0);m=rx(leg[i]*l);v=hp+m*(v-hp);n=m*n;}
if(a>0.0){vec3 ep=vec3(sx*.205,.76,0);mat3 m=rx(bend[i]*e*a);v=ep+m*(v-ep);n=m*n;vec3 sp=vec3(sx*.145,.95,0);m=rz(sx*arm[2+i]*a)*rx(arm[i]*a);v=sp+m*(v-sp);n=m*n;}
float up=max(smoothstep(.60,.80,P.y),step(.5,a));vec3 bp=vec3(0,.64,0);mat3 m=rx(bend.z*up);v=mix(v,bp+m*(v-bp),step(.001,up));n=mix(n,m*n,step(.001,up));if(CUSTOM1.x>0.0){vec3 np=bp+rx(bend.z)*(vec3(0,1.04,0)-bp);mat3 q=ry(bend.w*CUSTOM1.x);v=np+q*(v-np);n=q*n;}
VERTEX=v;NORMAL=normalize(n);}
void fragment(){vec3 n=normalize(N);vec3 w=pow(abs(n),vec3(4.0));w/=w.x+w.y+w.z;vec3 q=P/.42;vec4 nr=texture(tn,q.zy)*w.x+texture(tn,q.xz)*w.y+texture(tn,q.xy)*w.z;vec3 tx=texture(ta,q.zy).rgb*w.x+texture(ta,q.xz).rgb*w.y+texture(ta,q.xy).rgb*w.z;
vec4 c=COLOR/max(.001,COLOR.r+COLOR.g+COLOR.b+COLOR.a);float cloth=c.r+c.g;vec3 col=shirt.rgb*c.r+pants.rgb*c.g;col*=tx*1.25;col+=face.rgb*c.b*(.88+.2*tx.r)+boot.rgb*c.a;float mud=smoothstep(.30,.02,P.y+tx.r*.12)*.6;col=mix(col,vec3(.115,.085,.055),mud);float eye=X.x;col*=1.0-.92*eye;
ALBEDO=col*mix(.55,1.0,X.y);AO=X.y;AO_LIGHT_AFFECT=.3;ROUGHNESS=mix(.94,.52,c.b+c.a*.6);SPECULAR=.35;vec2 b=(nr.xy*2.0-1.0)*.9*cloth;vec3 vt=normalize(cross(NORMAL,vec3(0,1,0.02)));NORMAL=normalize(NORMAL+vt*b.x+cross(vt,NORMAL)*b.y);BACKLIGHT=face.rgb*c.b*vec3(.35,.12,.08);}"
static func human() -> ShaderMaterial:
	if not _mats.has("human"): start(); var m := ShaderMaterial.new(); m.shader = _shader("human", HUMAN); m.set_shader_parameter("ta", tex("cloth_a")); m.set_shader_parameter("tn", tex("cloth_n")); _mats["human"] = m
	return _mats["human"]
