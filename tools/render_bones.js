// 역동적인 뼈소리 라이브러리를 Web Audio(OfflineAudioContext)로 합성해서 WAV 로 저장
// 사용법: node tools/render_bones.js <출력폴더>   (Playwright 의 Chromium 사용)
const { chromium } = require('playwright');
const fs = require('fs');
const out = process.argv[2];

const pageCode = `
function clamp(x,a,b){return x<a?a:x>b?b:x}
function R(a,b){return a+Math.random()*(b-a)}
async function render(kind,dur){
  var SR=44100,AC=new OfflineAudioContext(1,Math.ceil(SR*dur),SR);
  var master=AC.createGain();master.gain.value=0.9;var comp=AC.createDynamicsCompressor();
  master.connect(comp);comp.connect(AC.destination);
  var n=SR*3,noise=AC.createBuffer(1,n,SR),d=noise.getChannelData(0),b=0;
  for(var i=0;i<n;i++){var w=Math.random()*2-1;b=(b+0.02*w)/1.02;d[i]=clamp(w*0.6+b*6,-1,1)}
  function burst(t,du,f,q,g,type){var s=AC.createBufferSource();s.buffer=noise;var fl=AC.createBiquadFilter();fl.type=type||'bandpass';fl.frequency.value=f;fl.Q.value=q;
    var gn=AC.createGain();gn.gain.setValueAtTime(0.0001,t);gn.gain.exponentialRampToValueAtTime(Math.max(0.0002,g),t+0.002);gn.gain.exponentialRampToValueAtTime(0.0001,t+du);
    s.connect(fl);fl.connect(gn);gn.connect(master);s.start(t,Math.random()*2);s.stop(t+du+0.05)}
  function tone(t,f0,f1,du,g,type){var o=AC.createOscillator();o.type=type||'sine';o.frequency.setValueAtTime(f0,t);o.frequency.exponentialRampToValueAtTime(Math.max(20,f1),t+du);
    var gn=AC.createGain();gn.gain.setValueAtTime(0.0001,t);gn.gain.exponentialRampToValueAtTime(Math.max(0.0002,g),t+0.005);gn.gain.exponentialRampToValueAtTime(0.0001,t+du);
    o.connect(gn);gn.connect(master);o.start(t);o.stop(t+du+0.05)}
  // 기본 크랙 (프로토타입과 같은 구성) k: 음높이, pw: 세기
  function crack(t,pw,k){burst(t,0.06,3400*k,1.2,0.9*pw);burst(t+0.014,0.04,1900*k,2,0.7*pw);burst(t+0.04,0.07,950*k,1.5,0.55*pw);
    burst(t,0.3,230*k,9,0.3*pw);tone(t,130*k,45*k,0.14,0.8*pw)}
  function click(t,f,g){burst(t,R(0.008,0.02),f,R(2,4),g)}
  function thump(t,g){tone(t,R(95,125),38,0.2,g);burst(t,0.14,170,4,g*0.5)}
  function crunch(t,du,density,f){var c=Math.floor(du*density);for(var i=0;i<c;i++){click(t+Math.random()*du,f*R(0.55,1.6),R(0.12,0.45))}}
  function creak(t,du,f0,f1,g){var s=AC.createBufferSource();s.buffer=noise;var fl=AC.createBiquadFilter();fl.type='bandpass';fl.Q.value=9;
    fl.frequency.setValueAtTime(f0,t);fl.frequency.exponentialRampToValueAtTime(f1,t+du);var gn=AC.createGain();gn.gain.setValueAtTime(0.0001,t);
    gn.gain.exponentialRampToValueAtTime(g,t+du*0.3);gn.gain.exponentialRampToValueAtTime(0.0001,t+du);s.connect(fl);fl.connect(gn);gn.connect(master);s.start(t,Math.random());s.stop(t+du+0.05)}
  var t=0.01;
  var K={
    ttuk:function(){crack(t,1,R(0.9,1.15));thump(t,0.5)},                                  // 뚝
    ttak:function(){crack(t,0.9,R(1.3,1.6))},                                             // 딱
    udu:function(){var c=Math.floor(R(3,5)),tt=t,gap=R(0.09,0.12);                        // 우두둑
      for(var i=0;i<c;i++){crack(tt,0.6+0.5*i/(c-1),R(0.85,1.2));tt+=gap;gap*=R(0.7,0.85)}thump(tt,0.6)},
    udeuk:function(){crunch(t,R(0.12,0.18),R(110,150),R(1600,2400));crack(t+R(0.16,0.22),1.1,R(0.9,1.1));thump(t+0.2,0.5)}, // 우드득
    udeudeuk:function(){var c=Math.floor(R(6,10)),sp=R(0.035,0.05),f=R(1200,1700);      // 우드드덕
      for(var i=0;i<c;i++){click(t+i*sp,f*(1+i*0.06),0.5);burst(t+i*sp,0.03,400,3,0.25)}crack(t+c*sp+0.03,1.2,R(0.9,1.05));thump(t+c*sp+0.03,0.7)},
    ugeujeok:function(){creak(t,0.3,R(250,350),R(700,900),0.35);crunch(t+0.05,0.32,R(220,300),R(800,1100));crack(t+R(0.2,0.3),0.8,R(0.75,0.9))}, // 우그적
    ppudeuk:function(){var du=R(0.4,0.55);creak(t,du,R(220,300),R(1200,1600),0.4);crunch(t+du*0.5,du*0.5,90,1800);
      crack(t+du,1,R(1,1.15));crack(t+du+R(0.07,0.1),1.1,R(0.85,1))},                     // 뿌드득
    kkudeuk:function(){var c=Math.floor(R(2,4)),tt=t;for(var i=0;i<c;i++){crack(tt,1,R(0.55,0.75));thump(tt,0.6);tt+=R(0.08,0.14)}} // 꾸드득
  };
  K[kind]();
  var buf=await AC.startRendering(),x=buf.getChannelData(0),len=x.length;
  var nn=len,ab=new ArrayBuffer(44+nn*2),v=new DataView(ab);
  function ws(o,s){for(var i=0;i<s.length;i++)v.setUint8(o+i,s.charCodeAt(i))}
  ws(0,'RIFF');v.setUint32(4,36+nn*2,true);ws(8,'WAVE');ws(12,'fmt ');v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,1,true);
  v.setUint32(24,SR,true);v.setUint32(28,SR*2,true);v.setUint16(32,2,true);v.setUint16(34,16,true);ws(36,'data');v.setUint32(40,nn*2,true);
  for(var i=0;i<nn;i++)v.setInt16(44+i*2,clamp(x[i],-1,1)*32767,true);
  var by=new Uint8Array(ab),bin='';for(var i=0;i<by.length;i++)bin+=String.fromCharCode(by[i]);return btoa(bin);
}`;

const kinds = { ttuk: 0.5, ttak: 0.4, udu: 0.9, udeuk: 0.7, udeudeuk: 0.9, ugeujeok: 0.8, ppudeuk: 1.0, kkudeuk: 0.9 };
const VARIANTS = 3;
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent('<html><body></body></html>');
  await page.addScriptTag({ content: pageCode });
  for (const [kind, dur] of Object.entries(kinds)) {
    for (let i = 1; i <= VARIANTS; i++) {
      const b64 = await page.evaluate(([k, d]) => render(k, d), [kind, dur]);
      fs.writeFileSync(`${out}/${kind}${i}.wav`, Buffer.from(b64, 'base64'));
      console.log(`${kind}${i}`);
    }
  }
  await browser.close();
})();
