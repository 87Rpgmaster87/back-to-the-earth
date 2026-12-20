const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage();p.on('pageerror',e=>console.log('err',e.message));
await p.goto('http://127.0.0.1:8765/anim.html');await p.waitForFunction('window.ready===true',{timeout:60000});
fs.mkdirSync('/tmp/r3d/fr',{recursive:true});
const dirs={down:0,up:180,right:90,left:-90};
const N=8;
const modes={walk:{amp:0.4,stride:0.8,lift:0.8},run:{amp:1.15,stride:1.25,lift:1.1}};
for(const [m,g] of Object.entries(modes)) for(const [n,y] of Object.entries(dirs)) for(let f=0;f<N;f++){
 const d=await p.evaluate(([ph,y,g])=>shot(ph,y,45,g),[f/N,y,g]);fs.writeFileSync(`/tmp/r3d/fr/${m}_${n}_${f}.png`,Buffer.from(d.split(',')[1],'base64'));}
await b.close();})();
