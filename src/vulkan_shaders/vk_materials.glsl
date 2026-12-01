// MAT-LITE, OpenAI Codex, 2026-09-24. GPL-2.0-or-later.
#ifndef MATERIAL_SET
#define MATERIAL_SET 0
#endif
layout(set=MATERIAL_SET,binding=1) uniform sampler2D materialNH;
layout(set=MATERIAL_SET,binding=2) uniform sampler2D materialProps;
layout(set=MATERIAL_SET,binding=3) uniform sampler2D materialEnvironment;
layout(set=MATERIAL_SET,binding=4) uniform sampler2D waterBackground;
#ifdef MATERIAL_ALIAS
layout(location=10) in vec3 materialPosition;
layout(location=11) in vec3 materialGeometricNormal;
const bool matModel=true;
#else
layout(location=4) in vec3 materialPosition;
const bool matModel=false;
#endif
vec3 matN,matV;mat3 matTBN;vec2 matMetric;
void matFrame(vec2 uv) {
 vec3 dx=dFdx(materialPosition),dy=dFdy(materialPosition);vec2 ux=dFdx(uv),uy=dFdy(uv);
 matV=normalize(cv.matCamera.xyz-materialPosition);
 matN=normalize(cross(dx,dy));
#ifdef MATERIAL_ALIAS
 matN=normalize(materialGeometricNormal);
#endif
 if(dot(matN,matV)<0)matN=-matN;
 float det=ux.x*uy.y-ux.y*uy.x;
 vec3 t=abs(det)>1e-10?(dx*uy.y-dy*ux.y)/det:vec3(1,0,0);
 vec3 b=abs(det)>1e-10?(dy*ux.x-dx*uy.x)/det:vec3(0,1,0);
 matMetric=max(vec2(length(t),length(b)),vec2(1));
 t=normalize(t-matN*dot(matN,t));b=normalize(b-matN*dot(matN,b)-t*dot(t,b));
 matTBN=mat3(t,b,matN);
}
bool matAvailable(vec2 uv) { return cv.mat0.x>.5 && textureLod(materialProps,uv,0).a>.001
#ifndef MATERIAL_ALIAS
 && !worldFlag(VK_WORLD_TEXTURELESS)
#endif
; }
vec2 matUV(vec2 uv) {
 if(!matAvailable(uv))return uv;
 matFrame(uv);
 if(cv.mat0.z<.5)return uv;
 int flags=int(round(textureLod(materialProps,uv,0).a*255));if((flags&2)==0)return uv;
 vec3 v=transpose(matTBN)*matV;
 float fade=smoothstep(.05,.25,v.z)*(1-smoothstep(cv.matExtra.z*.65,cv.matExtra.z,length(cv.matCamera.xyz-materialPosition)));
 vec2 delta=v.xy/max(v.z,.15)*cv.mat0.w/matMetric*fade;
 vec2 gx=dFdx(uv),gy=dFdy(uv);
 if(cv.mat0.z<1.5)return uv+delta*(textureGrad(materialNH,uv,gx,gy).a-.5);
 int steps=int(clamp(cv.matExtra.y,8,48));float depth=0,prev=0;
 for(int i=0;i<48;++i){if(i>=steps)break;float h=1-textureGrad(materialNH,uv+delta*(.5-depth),gx,gy).a;if(depth>=h)break;prev=depth;depth+=1.0/float(steps);}
 for(int j=0;j<5;++j){float mid=(prev+depth)*.5;float h=1-textureGrad(materialNH,uv+delta*(.5-mid),gx,gy).a;if(mid<h)prev=mid;else depth=mid;}
 return uv+delta*(.5-(prev+depth)*.5);
}
vec3 matNormal(vec2 uv) {
 vec3 n=texture(materialNH,uv).xyz*2-1;n.xy*=cv.mat0.y;
 return normalize(matTBN*normalize(n));
}
vec3 matEnvironment(vec3 direction,float rough) {
 vec2 uv=vec2(atan(direction.y,direction.x)/(2*3.14159265)+.5,acos(clamp(direction.z,-1,1))/3.14159265);
 return hdrDecode(textureLod(materialEnvironment,uv,rough*7).rgb);
}
float matShadow(int i,vec3 p,vec3 geometric) {
 if(sl.colors[i].w<=0)return 1;
 vec3 d=p-sl.positions[i].xyz;int face=sl.directions[i].w>0?0:shadowFaceIndex(d),tile=i*6+face;
 vec3 q=sl.directions[i].w>0?shadowSpot(d,sl.directions[i]):shadowFace(d,face);
 vec2 base=vec2(tile%6,tile/6)*sl.settings.y,pixel=base+(q.xy/max(q.z,.01)*.5+.5)*sl.settings.y;
 float ref=shadowDepth(max(1.0,q.z-sl.settings.z*(1+2*(1-max(0,dot(geometric,normalize(-d)))))),sl.positions[i].w),sum=0;
 for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x)sum+=step(ref,texture(shadowAtlas,clamp(pixel+vec2(x,y)*sl.settings.w,base+.5,base+sl.settings.y-.5)*sl.viewport.zw).r);
 return mix(1,sum/9,sl.colors[i].w);
}
vec3 matShade(vec2 uv,vec3 color,vec3 baked) {
 if(!matAvailable(uv))return hdrMaterial(color)*cvLighting(shadowLighting(baked),matModel);
 vec3 n=matNormal(uv),base=hdrDecode(color);vec4 props=texture(materialProps,uv);
 float metal=cv.matExtra.w>.5?clamp(props.b*cv.mat1.w,0,1):0;
 float rough=clamp(props.g*cv.mat1.z/max(cv.mat1.y,.05),.06,1),a=rough*rough,a2=a*a;
 vec3 f0=mix(vec3(.04),base,metal);
 float reflectivity=mix(props.r,1,metal);
 if((int(round(props.a*255))&8)!=0 && cv.matCamera.w>.5){metal=1;rough=.06;f0=vec3(1);reflectivity=1;a=rough*rough;a2=a*a;}
 // MAT-STYLE-001: style irradiance before multiplying by the texture, just as
 // the legacy path does. Styling the combined color flattens painted detail
 // and changes its hues whenever a surface has a material sidecar.
 vec3 lit=cvLighting(shadowLightingNormal(baked,n),matModel);
 // Preserve the SDR lightmap response; only extra reflected energy is linear.
 vec3 result=(hdrScene?base*lit:hdrDecode(color*lit))*(1-metal);
 for(int i=0;i<8;++i) {
  if(i>=int(sl.settings.x))break;
  vec3 d=sl.positions[i].xyz-materialPosition;float dist=length(d),radius=sl.positions[i].w;
  if(dist<1||dist>=radius)continue;
  vec3 l=d/dist,h=normalize(l+matV);float nl=max(dot(n,l),0),nv=max(dot(n,matV),.001),nh=max(dot(n,h),0),vh=max(dot(matV,h),0);
  float cone=sl.directions[i].w>0?smoothstep(sl.directions[i].w,mix(sl.directions[i].w,1,.2),dot(-l,sl.directions[i].xyz)):1;
  float denom=nh*nh*(a2-1)+1,D=a2/(3.14159265*denom*denom),k=(rough+1)*(rough+1)/8;
  float G=nv/(nv*(1-k)+k)*nl/max(nl*(1-k)+k,.001);
  vec3 F=f0+(1-f0)*pow(1-vh,5);
  result+=D*G*F/max(4*nv*nl,.001)*nl*shadowCookie(i,-d)*sl.colors[i].rgb*(radius-dist)/128*cone*matShadow(i,materialPosition,matN)*sl.material[i].z*reflectivity*cv.mat1.x;
 }
 vec3 fres=f0+(1-f0)*pow(1-max(dot(n,matV),0),5);
 if(cv.matExtra.x>0)result+=matEnvironment(reflect(-matV,n),rough)*fres*cv.matExtra.x*reflectivity;
 return hdrScene?result:hdrEncode(result);
}
#ifndef MATERIAL_ALIAS
vec3 matWater(vec2 uv,vec3 original) {
 if(pushConstants.surfaceType<.5||pushConstants.surfaceType>1.5)return original;
 if(cv.water.x<=0 && cv.water.z<=0)return original;
 matFrame(uv);float t=cv.matView.z;
 vec2 waves=(sin(uv*vec2(7,9)+t*vec2(.9,-.7))+cos(uv.yx*vec2(11,5)+t*vec2(.6,.8)))*.5*cv.water.y;
 vec3 n=normalize(matN+matTBN[0]*waves.x*.15+matTBN[1]*waves.y*.15);
 float fres=.02+.98*pow(1-clamp(dot(n,matV),0,1),5);
 vec3 color=original;
 if(cv.water.x>0 && cv.matView.w<.5) {
  vec2 st=gl_FragCoord.xy/cv.matView.xy;
  vec2 offset=waves*cv.water.x/cv.matView.xy;
  vec2 q=clamp(st+offset,vec2(.5)/cv.matView.xy,1-vec2(.5)/cv.matView.xy);
  vec3 behind=texture(waterBackground,q).rgb;
  color=mix(behind,original,clamp(cv.water.w,0,1));
 }
 vec3 reflection=matEnvironment(reflect(-matV,n),.12);if(!hdrScene)reflection=hdrEncode(reflection);
 return mix(color,reflection,clamp(fres*cv.water.z,0,1));
}

#endif
