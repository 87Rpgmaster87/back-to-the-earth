const {chromium}=require('playwright');const fs=require('fs');
const S=Math.sin, PI=Math.PI;
const sm=(a,b,x)=>{const t=Math.min(1,Math.max(0,(x-a)/(b-a)));return t*t*(3-2*t);};
// each mode: frames, fn(f,N) -> [phase, params]
const MODES={
 walk:[8,(f,N)=>[f/N,{amp:0.4,stride:0.8,lift:0.8}]],
 run:[8,(f,N)=>[f/N,{amp:1.15,stride:1.25,lift:1.1}]],
 idle:[8,(f,N)=>{const t=f/N;return [t,{amp:0.22,stride:0.06,lift:0.05,dy:-0.015+0.01*S(t*2*PI),headYaw:0.18*S(t*2*PI),tail:0.08*S(t*2*PI+1)}];}],
 sniff:[8,(f,N)=>{const t=f/N;return [t,{amp:0.25,stride:0.1,lift:0.08,dy:-0.03,headPitch:0.7+0.12*S(t*4*PI),headYaw:0.35*S(t*2*PI),bodyPitch:0.06}];}],
 attack:[8,(f,N)=>{ // crouch, lunge, tail strike, recover
   const k=[0,0.15,0.3,1,1,0.75,0.4,0.1][f], tl=[0,0.1,0.25,0.5,1.0,1.15,0.6,0.15][f];
   return [f/N,{amp:0.35+0.4*k,stride:0.12,lift:0.1,dy:(f<3?-0.04*f/2:0.05*k), dz:0.16*k, bodyPitch:-0.18*k+(f<3?0.06*f/2:0), headPitch:-0.35*k, tail:tl, front:0.6*k}];}],
 scratch:[8,(f,N)=>{const t=f/N;return [t,{amp:0.3,stride:0.08,lift:0.06,bodyPitch:-0.38,dy:0.03,front:0.55,frontAlt:0.4*S(t*2*PI),headPitch:-0.1,headYaw:0.12*S(t*4*PI),tail:0.15+0.08*S(t*2*PI)}];}],
 roar:[8,(f,N)=>{const k=[0,0.4,0.8,1,1,1,0.6,0.2][f];return [f/N,{amp:0.3,stride:0.06,lift:0.05,bodyPitch:-0.2*k,headPitch:-0.7*k,headYaw:0.08*S(f*3),tail:0.6*k,front:0.25*k,dy:0.02*k}];}],
 hit:[4,(f,N)=>{const k=[1,0.7,0.35,0][f];return [f/N,{stride:0.1,lift:0.08,amp:0.4,dz:-0.06*k,bodyPitch:0.08*k,headPitch:-0.3*k,tail:-0.2*k}];}],
 death:[8,(f,N)=>{const k=sm(0,7,f);const tw=S(f*1.7)*(1-k); // sags down where it stands, last twitches
   return [f/N,{stride:0.15*(1-k),lift:0.1*(1-k),amp:0.35*(1-k)+0.05,dy:-0.28*k,curl:0.22*k+0.06*tw,headPitch:0.55*k,tail:-0.35*k,bodyPitch:0.05*k}];}],
};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage();p.on('pageerror',e=>console.log('err',e.message));
await p.goto('http://127.0.0.1:8765/anim.html');await p.waitForFunction('window.ready===true',{timeout:60000});
fs.mkdirSync('/tmp/r3d/fr2',{recursive:true});
const dirs={down:0,up:180,right:90,left:-90};
const only=process.argv[2]?process.argv[2].split(','):Object.keys(MODES);
for(const m of only){const [N,fn]=MODES[m];
 for(const [n,y] of Object.entries(dirs)) for(let f=0;f<N;f++){
  const [ph,g]=fn(f,N);
  const d=await p.evaluate(([ph,y,g])=>shot(ph,y,45,g),[ph,y,g]);fs.writeFileSync(`/tmp/r3d/fr2/${m}_${n}_${f}.png`,Buffer.from(d.split(',')[1],'base64'));}}
await b.close();})();
