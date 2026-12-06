// 프로토타입의 Web Audio 효과음을 OfflineAudioContext 로 렌더링해서 WAV 로 저장
const { chromium } = require('playwright');
const fs = require('fs');
const out = process.argv[2];

const pageCode = `
function clamp(x,a,b){return x<a?a:x>b?b:x}
function makeNoise(AC){var n=AC.sampleRate*3,buf=AC.createBuffer(1,n,AC.sampleRate),d=buf.getChannelData(0),b=0,i,w;
  for(i=0;i<n;i++){w=Math.random()*2-1;b=(b+0.02*w)/1.02;d[i]=clamp(w*0.6+b*6,-1,1)}return buf}
async function render(name,dur,loop){
  var AC=new OfflineAudioContext(1,Math.ceil(44100*dur),44100);
  var master=AC.createGain();master.gain.value=0.9;var comp=AC.createDynamicsCompressor();
  master.connect(comp);comp.connect(AC.destination);
  var noiseBuf=makeNoise(AC);
  function out(n){n.connect(master)}
  function burst(t0,dur,freq,q,gain,pan,type){var s=AC.createBufferSource();s.buffer=noiseBuf;
    var f=AC.createBiquadFilter();f.type=type||'bandpass';f.frequency.value=freq;f.Q.value=q;
    var g=AC.createGain();g.gain.setValueAtTime(0.0001,t0);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002,gain),t0+0.003);
    g.gain.exponentialRampToValueAtTime(0.0001,t0+dur);
    s.connect(f);f.connect(g);out(g);s.start(t0,Math.random()*2);s.stop(t0+dur+0.05)}
  function tone(t0,f0,f1,dur,gain,pan,type){var o=AC.createOscillator();o.type=type||'sine';
    o.frequency.setValueAtTime(f0,t0);o.frequency.exponentialRampToValueAtTime(Math.max(20,f1),t0+dur);
    var g=AC.createGain();g.gain.setValueAtTime(0.0001,t0);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002,gain),t0+0.006);
    g.gain.exponentialRampToValueAtTime(0.0001,t0+dur);
    o.connect(g);out(g);o.start(t0);o.stop(t0+dur+0.05)}
  var t0=0.005;
  var sfx={
    crack:function(pw,k){pw=pw||1;k=k||1;burst(t0,0.06,3400*k,1.2,0.9*pw);burst(t0+0.014,0.04,1900*k,2,0.7*pw);
      burst(t0+0.04,0.07,950*k,1.5,0.55*pw);burst(t0,0.3,230*k,9,0.3*pw);tone(t0,130*k,45*k,0.14,0.8*pw)},
    pop:function(k){k=k||1;burst(t0,0.035,2400*k,2.2,0.4);tone(t0,170*k,80*k,0.08,0.35)},
    tap:function(v){v=v||0.4;tone(t0,190,110,0.07,0.3*v);burst(t0,0.02,1400,3,0.12*v)},
    hurt:function(){tone(t0,380,190,0.32,0.22,0,'triangle');tone(t0+0.02,300,150,0.3,0.12,0,'sawtooth')},
    chime:function(){tone(t0+0.01,660,660,0.7,0.12);tone(t0+0.13,990,990,0.9,0.1);tone(t0+0.27,1320,1320,1.0,0.06)},
    snap:function(){sfx.crack(1.2);burst(t0+0.1,0.5,300,3,0.25)}
  };
  if(name==='creak'){ // 삐걱(누르는 동안 반복 재생, 피치/볼륨은 Roblox 에서 조절)
    var s=AC.createBufferSource();s.buffer=noiseBuf;s.loop=true;var f=AC.createBiquadFilter();f.type='bandpass';f.Q.value=6;f.frequency.value=600;
    var g=AC.createGain();g.gain.value=0.25;s.connect(f);f.connect(g);out(g);s.start(0);
  }else if(name==='ambient'){
    var s=AC.createBufferSource();s.buffer=noiseBuf;s.loop=true;var f=AC.createBiquadFilter();f.type='lowpass';f.frequency.value=420;
    var g=AC.createGain();g.gain.value=0.05;s.connect(f);f.connect(g);out(g);s.start(0);
    [[98,0.012],[147,0.008],[196.5,0.005]].forEach(function(p){var o=AC.createOscillator();o.frequency.value=p[0];
      var og=AC.createGain();og.gain.value=p[1];o.connect(og);og.connect(master);o.start(0)});
  }else{
    var parts=name.split(':');var fn=sfx[parts[0]];fn(parts[1]?parseFloat(parts[1]):undefined,parts[2]?parseFloat(parts[2]):undefined);
  }
  var buf=await AC.startRendering();var d=buf.getChannelData(0);
  if(loop){ // 이어 붙여도 툭 끊기지 않게 양끝 페이드
    var fl=2205;for(var i=0;i<fl;i++){var a=i/fl;d[i]*=a;d[d.length-1-i]*=a}}
  // 16bit WAV
  var n=d.length,ab=new ArrayBuffer(44+n*2),v=new DataView(ab);
  function ws(o,s){for(var i=0;i<s.length;i++)v.setUint8(o+i,s.charCodeAt(i))}
  ws(0,'RIFF');v.setUint32(4,36+n*2,true);ws(8,'WAVE');ws(12,'fmt ');v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,1,true);
  v.setUint32(24,44100,true);v.setUint32(28,88200,true);v.setUint16(32,2,true);v.setUint16(34,16,true);ws(36,'data');v.setUint32(40,n*2,true);
  for(var i=0;i<n;i++)v.setInt16(44+i*2,Math.max(-1,Math.min(1,d[i]))*32767,true);
  var bytes=new Uint8Array(ab),bin='';for(var i=0;i<bytes.length;i++)bin+=String.fromCharCode(bytes[i]);return btoa(bin);
}`;

const list = [
  ['crack1','crack:1:1',0.45],['crack2','crack:1:0.9',0.45],['crack3','crack:1.1:1.12',0.45],['crack4','crack:0.95:0.8',0.45],
  ['snap','snap',0.8],['pop1','pop:1',0.25],['pop2','pop:1.2',0.25],['tap','tap:1',0.2],
  ['hurt','hurt',0.5],['chime','chime',1.4],['creak','creak',2.0,true],['ambient','ambient',8.0,true],
];
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent('<html><body></body></html>');
  await page.addScriptTag({ content: pageCode });
  for (const [file, name, dur, loop] of list) {
    const b64 = await page.evaluate(([n, d, l]) => render(n, d, l), [name, dur, !!loop]);
    fs.writeFileSync(`${out}/${file}.wav`, Buffer.from(b64, 'base64'));
    console.log(file, Buffer.from(b64, 'base64').length);
  }
  await browser.close();
})();
