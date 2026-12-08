// 2층 시술실/환자 음성용 소리 합성 → WAV (브라우저 없이 node 로 바로)
// 사용법: node tools/render_extra.js assets/sfx
//   voice1~3  : 「어흐~」 시원할 때 내는 소리 (성대 펄스 + 포먼트 필터)
//   cupon     : 부항 붙일 때 쪽
//   cupoff1~3 : 부항 뗄 때 뽁 (게임에서 피치를 바꿔 뾰보뵤)
//   clink     : 부항 컵이 바닥에 떨어지는 소리
//   flick     : 라이터 불 붙이는 소리
//   crackle   : 뜸 타는 소리 (반복 재생용)
const fs = require('fs');
const out = process.argv[2] || 'assets/sfx';
const SR = 44100;

function R(a, b) { return a + Math.random() * (b - a); }
function clamp(x, a, b) { return x < a ? a : x > b ? b : x; }

function writeWav(name, x) {
  let peak = 0;
  for (const v of x) peak = Math.max(peak, Math.abs(v));
  const k = peak > 0 ? 0.92 / peak : 1;
  const n = x.length, buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 2, 4); buf.write('WAVE', 8); buf.write('fmt ', 12);
  buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(1, 22); buf.writeUInt32LE(SR, 24);
  buf.writeUInt32LE(SR * 2, 28); buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34); buf.write('data', 36);
  buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) buf.writeInt16LE(Math.round(clamp(x[i] * k, -1, 1) * 32767), 44 + i * 2);
  fs.writeFileSync(`${out}/${name}.wav`, buf);
  console.log(name, (n / SR).toFixed(2) + 's');
}

// 2극 공진기 (포먼트). 주파수/대역폭은 매 샘플 바뀔 수 있음
function Resonator() {
  let y1 = 0, y2 = 0;
  return function (x, f, bw) {
    const c = -Math.exp(-2 * Math.PI * bw / SR);
    const b = 2 * Math.exp(-Math.PI * bw / SR) * Math.cos(2 * Math.PI * f / SR);
    const a = 1 - b - c;
    const y = a * x + b * y1 + c * y2;
    y2 = y1; y1 = y;
    return y;
  };
}

function lerp(a, b, t) { return a + (b - a) * t; }
// 구간 값: [[시간, 값], ...] 선형 보간
function env(points, t) {
  if (t <= points[0][0]) return points[0][1];
  for (let i = 1; i < points.length; i++) {
    if (t <= points[i][0]) {
      const [t0, v0] = points[i - 1], [t1, v1] = points[i];
      return lerp(v0, v1, (t - t0) / (t1 - t0));
    }
  }
  return points[points.length - 1][1];
}

// 「어흐~」: 어(ʌ) 길게 → 흐(숨, ɯ 모양) 로 빠짐
function voice(opt) {
  const dur = opt.dur;
  const n = Math.floor(SR * dur);
  const x = new Float32Array(n);
  const f1 = Resonator(), f2 = Resonator(), f3 = Resonator(), f4 = Resonator(), nz1 = Resonator(), nz2 = Resonator();
  let phase = 0, period = 0, jitter = 1;
  const tEo = opt.eo; // 「어」 끝나는 시간
  let lp = 0, prevOut = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    // 음높이: 살짝 올라갔다가 길게 내려옴, 끝은 갈라지는 소리
    let f0 = env(opt.pitch, t) * (1 + 0.012 * Math.sin(2 * Math.PI * 5.2 * t));
    phase += f0 * jitter / SR;
    if (phase >= 1) {
      phase -= 1;
      jitter = 1 + R(-0.025, 0.025) + (t > tEo - 0.15 ? R(-0.12, 0.12) : 0);
    }
    // Rosenberg 성대 펄스
    const p = phase, op = 0.6, cl = 0.15;
    let g = 0;
    if (p < op * 0.66) g = 0.5 * (1 - Math.cos(Math.PI * p / (op * 0.66)));
    else if (p < op * 0.66 + cl) g = Math.cos(0.5 * Math.PI * (p - op * 0.66) / cl);
    const voiced = env([[0, 0], [0.06, 1], [tEo - 0.2, 0.9], [tEo, 0.35], [tEo + 0.12, 0.05], [dur, 0]], t);
    const breath = env([[0, 0.08], [tEo - 0.25, 0.1], [tEo, 0.5], [tEo + 0.08, 1], [dur - 0.25, 0.5], [dur, 0]], t);
    const noise = Math.random() * 2 - 1;
    const src = g * voiced + noise * 0.08 * voiced;
    // 포먼트: 어(ʌ) → 흐(ɯ)
    const m = clamp((t - (tEo - 0.1)) / 0.2, 0, 1);
    const F1 = lerp(opt.F[0], 360, m), F2 = lerp(opt.F[1], 1350, m), F3 = lerp(opt.F[2], 2450, m);
    let v = f1(src, F1, 90) * 1.0 + f2(src, F2, 110) * 0.55 + f3(src, F3, 160) * 0.25 + f4(src, 3500, 250) * 0.12;
    // 숨소리 (흐): 넓은 포먼트의 잡음
    const h = nz1(noise, F2, 400) * 0.6 + nz2(noise, F3, 600) * 0.4;
    v = v * 1.0 + h * breath * opt.breath;
    // 입술 방사(미분) + 부드럽게
    const d = v - prevOut; prevOut = v;
    lp = lp + 0.5 * (d - lp);
    x[i] = lp * env([[0, 0], [0.03, 1], [dur - 0.05, 1], [dur, 0]], t);
  }
  return x;
}

function sine(n, fn) { const x = new Float32Array(n); for (let i = 0; i < n; i++) x[i] = fn(i / SR); return x; }

// 뽁: 공기 빠지는 짧은 공명음 + 딸깍
function cupOff(k) {
  const dur = 0.16, n = Math.floor(SR * dur);
  const res = Resonator(), res2 = Resonator();
  let ph = 0;
  return sine(n, (t) => {
    const f = 380 * k + 900 * k * Math.min(1, t / 0.03);
    ph += f / SR;
    const tone = Math.sin(2 * Math.PI * ph) * Math.exp(-t * 38);
    const nz = Math.random() * 2 - 1;
    const click = res(nz, 2600 * k, 900) * Math.exp(-t * 260) * 2.2;
    const air = res2(nz, 1200 * k, 700) * Math.exp(-t * 60) * 0.5;
    return tone * 0.9 + click + air;
  });
}

// 쪽: 붙일 때 (낮게 빨려 들어감)
function cupOn() {
  const dur = 0.22, n = Math.floor(SR * dur);
  const res = Resonator();
  let ph = 0;
  return sine(n, (t) => {
    const f = 700 - 420 * Math.min(1, t / 0.08);
    ph += f / SR;
    const nz = Math.random() * 2 - 1;
    return Math.sin(2 * Math.PI * ph) * Math.exp(-t * 22) * 0.8 + res(nz, 900, 500) * Math.exp(-t * 90) * 1.2;
  });
}

// 유리컵 떨어지는 소리
function clink() {
  const dur = 0.45, n = Math.floor(SR * dur);
  const parts = [[2380, 9], [3870, 13], [5620, 18], [7300, 24]];
  return sine(n, (t) => {
    let s = 0;
    for (const [f, d] of parts) s += Math.sin(2 * Math.PI * f * t) * Math.exp(-t * d);
    return s * 0.3 + (Math.random() * 2 - 1) * Math.exp(-t * 400) * 0.5;
  });
}

// 라이터 치익
function flick() {
  const dur = 0.5, n = Math.floor(SR * dur);
  const res = Resonator(), res2 = Resonator();
  return sine(n, (t) => {
    const nz = Math.random() * 2 - 1;
    const strike = res(nz, 3500, 1500) * Math.exp(-t * 120) * 1.5;
    const flame = res2(nz, 600 + 400 * Math.min(1, t / 0.2), 900) * Math.min(1, t / 0.05) * Math.exp(-t * 4) * 0.7;
    return strike + flame;
  });
}

// 뜸 타는 소리 (2초, 반복 재생): 작은 탁탁 + 낮은 쉬익
function crackle() {
  const dur = 2, n = Math.floor(SR * dur);
  const x = new Float32Array(n);
  const hiss = Resonator();
  for (let i = 0; i < n; i++) x[i] = hiss(Math.random() * 2 - 1, 1800, 2500) * 0.08;
  const pops = 70;
  for (let k = 0; k < pops; k++) {
    const at = Math.floor(R(0, n - 2000)), f = R(1500, 5000), g = R(0.1, 0.6), d = R(300, 900);
    const r = Resonator();
    for (let j = 0; j < 1500; j++) x[at + j] += r(Math.random() * 2 - 1, f, f * 0.6) * g * Math.exp(-j / SR * d);
  }
  // 이음새가 안 튀게 앞뒤 섞기
  const fade = 2000;
  for (let i = 0; i < fade; i++) { const a = i / fade; x[i] = x[i] * a + x[n - fade + i] * (1 - a); }
  return x.slice(0, n - fade);
}

writeWav('voice1', voice({ dur: 1.35, eo: 0.85, pitch: [[0, 118], [0.15, 126], [0.6, 104], [0.85, 86], [1.35, 80]], F: [610, 1080, 2450], breath: 1.1 }));
writeWav('voice2', voice({ dur: 1.15, eo: 0.7, pitch: [[0, 150], [0.12, 162], [0.5, 132], [0.7, 110], [1.15, 100]], F: [640, 1150, 2550], breath: 1.0 }));
writeWav('voice3', voice({ dur: 1.7, eo: 1.15, pitch: [[0, 104], [0.25, 112], [0.55, 100], [0.7, 108], [1.0, 88], [1.15, 76], [1.7, 70]], F: [590, 1050, 2400], breath: 1.2 }));
writeWav('cupon', cupOn());
for (let i = 1; i <= 3; i++) writeWav('cupoff' + i, cupOff([1, 0.86, 1.15][i - 1]));
writeWav('clink', clink());
writeWav('flick', flick());
writeWav('crackle', crackle());
