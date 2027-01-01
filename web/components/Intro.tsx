"use client";

import { useEffect, useRef, useState } from "react";

// Same soil, top to bottom, as the app icon.
const soil = ["#6B8F5E", "#CDB98A", "#C49A3A", "#A5533A", "#5A4636"];

// Seconds from the start of the intro.
// Set once the intro has played, so it does not replay on every reload in the same tab.
const SEEN = "burrow-intro";
const POUR = 1.7;
const DRAIN = 3.35;
const END = 4.6;

const clamp = (v: number) => Math.min(1, Math.max(0, v));
const ramp = (t: number, from: number, to: number) => clamp((t - from) / (to - from));
const ease = (v: number) => v * v * (3 - 2 * v);

// Repeatable noise, so a frame redraws the same grains.
const noise = (n: number) => {
  const s = Math.sin(n * 127.1) * 43758.5453;
  return s - Math.floor(s);
};

/** The whole bank of soil, painted once: wavy strata, loose grain and pebbles. */
function paintSoil(w: number, h: number, dpr: number) {
  const bank = document.createElement("canvas");
  bank.width = w * dpr;
  bank.height = h * dpr;
  const c = bank.getContext("2d")!;
  c.scale(dpr, dpr);

  soil.forEach((color, i) => {
    c.beginPath();
    c.moveTo(0, h);
    for (let x = 0; x <= w + 8; x += 8) {
      const y = i ? (h / soil.length) * i + 9 * Math.sin(x / 70 + i * 1.9) + 4 * Math.sin(x / 23 + i) : 0;
      c.lineTo(x, y);
    }
    c.lineTo(w, h);
    c.fillStyle = color;
    c.fill();
  });

  const specks = Math.min(40000, (w * h) / 22);
  for (let i = 0; i < specks; i++) {
    const dark = noise(i + 0.3) < 0.55;
    c.fillStyle = dark ? `rgba(30,18,8,${0.1 + noise(i + 5) * 0.25})` : `rgba(255,244,214,${0.08 + noise(i + 9) * 0.22})`;
    const s = 1 + noise(i + 2) * 2;
    c.fillRect(noise(i) * w, noise(i + 0.7) * h, s, s);
  }

  for (let i = 0; i < 60; i++) {
    const x = noise(i + 11) * w;
    const y = h * 0.1 + noise(i + 23) * h * 0.9;
    const r = 3 + noise(i + 31) ** 3 * 11;
    for (const [dy, fill] of [[2, "rgba(0,0,0,.28)"], [0, "#8E9A92"], [-r * 0.25, "rgba(255,255,255,.18)"]] as const) {
      c.beginPath();
      c.ellipse(x, y + dy, fill.startsWith("rgba(255") ? r * 0.55 : r, fill.startsWith("rgba(255") ? r * 0.35 : r * 0.75, 0, 0, 7);
      c.fillStyle = fill;
      c.fill();
    }
  }
  return bank;
}

/** The mole: a hole opens, eyes come up, look around, blink and duck away. */
function drawBurrow(c: CanvasRenderingContext2D, w: number, h: number, t: number) {
  const open = ease(ramp(t, 1.65, 1.95)) * (1 - ease(ramp(t, 3.1, 3.35)));
  if (!open) return;
  const rx = Math.min(160, w * 0.35) * open;
  const ry = rx * 0.64;
  const x = w / 2;
  const y = h / 2;
  const oval = (cx: number, cy: number, a: number, b: number, fill: string | CanvasGradient) => {
    c.beginPath();
    c.ellipse(cx, cy, a, b, 0, 0, 7);
    c.fillStyle = fill;
    c.fill();
  };

  // Spoil heaped round the mouth.
  oval(x, y - ry * 0.2, rx * 1.13, ry * 1.12, "rgba(255,236,190,.22)");
  for (let i = 0; i < 46; i++) {
    const a = (i / 46) * Math.PI * 2;
    const d = 1.04 + noise(i + 41) * 0.22;
    oval(x + Math.cos(a) * rx * d, y + Math.sin(a) * ry * d, 2 + noise(i + 43) * 6 * open, 2 + noise(i + 47) * 4 * open, soil[2 + (i % 2)]);
  }
  const dark = c.createLinearGradient(0, y - ry, 0, y + ry);
  dark.addColorStop(0, "#241710");
  dark.addColorStop(1, "#070504");
  oval(x, y, rx, ry, dark);

  c.save();
  c.beginPath();
  c.ellipse(x, y, rx, ry, 0, 0, 7);
  c.clip();
  const rise = ease(ramp(t, 1.9, 2.2)) * (1 - ease(ramp(t, 2.85, 3.1)));
  const ey = y - ry * 0.08 + (1 - rise) * ry * 1.4;
  const look = Math.sin(ramp(t, 2.25, 2.7) * Math.PI * 2);
  const blink = 1 - Math.max(0, 1 - Math.abs(t - 2.75) / 0.08) * 0.9;
  for (const side of [-1, 1]) {
    const ex = x + side * rx * 0.32;
    oval(ex, ey, rx * 0.1, rx * 0.12 * blink, "#f6f7f3");
    oval(ex + look * rx * 0.04, ey, rx * 0.047, rx * 0.06 * blink, "#1b120c");
    oval(ex + look * rx * 0.04 + rx * 0.015, ey - rx * 0.025 * blink, rx * 0.014, rx * 0.014 * blink, "#fff");
  }
  c.restore();
}

function frame(c: CanvasRenderingContext2D, bank: HTMLCanvasElement, w: number, h: number, dpr: number, t: number) {
  c.clearRect(0, 0, w, h);

  if (t < DRAIN) {
    // Surface of the pile: rises while three streams heap mounds under themselves.
    const p = ramp(t, 0.15, POUR);
    const streams = [0.22, 0.55, 0.82].map((s) => s * w);
    const surface = (x: number) => {
      const heap = streams.reduce((m, s) => Math.max(m, 1 - Math.abs(x - s) / (w * 0.28)), 0);
      return h - ease(p) * (h + 40) - heap * h * 0.22 * Math.sin(p * Math.PI) + 3 * Math.sin(x / 11 + t * 9) * (1 - p);
    };
    c.save();
    c.beginPath();
    c.moveTo(0, h);
    for (let x = 0; x <= w + 6; x += 6) c.lineTo(x, surface(x));
    c.lineTo(w, h);
    c.clip();
    c.drawImage(bank, 0, 0, w, h);
    c.restore();

    if (t < POUR) {
      streams.forEach((sx, s) => {
        for (let i = 0; i < 150; i++) {
          const fall = (t * 1.5 + noise(i + s * 300)) % 1;
          const y = fall * fall * Math.max(0, surface(sx));
          const spread = (noise(i + s * 97) - 0.5) * (10 + fall * 34);
          c.fillStyle = soil[(s + 1 + (i % 2)) % soil.length];
          c.fillRect(sx + spread, y, 2 + noise(i) * 2, 3 + fall * 9);
        }
      });
    }
    drawBurrow(c, w, h, t);
    return;
  }

  // The floor gives way: the middle drains first and the collapse spreads outwards.
  const d = t - DRAIN;
  const col = 5;
  for (let x = 0, n = 0; x < w; x += col, n++) {
    const wait = (Math.abs(x - w / 2) / w) * 0.55 + noise(n) * 0.09;
    const k = Math.max(0, d - wait);
    const y = k * k * h * 2.6;
    if (y >= h) continue;
    c.drawImage(bank, x * dpr, 0, col * dpr, h * dpr, x, y, col + 0.5, h);
    // Grains torn loose above the falling face.
    for (let i = 0; i < 3 && k > 0; i++) {
      const lag = noise(n * 3 + i);
      c.fillStyle = soil[(n + i) % soil.length];
      c.fillRect(x + lag * col, y * (0.45 + lag * 0.5) - 4, 2 + lag * 2, 3 + lag * 5);
    }
  }
}

export default function Intro() {
  const [done, setDone] = useState(false);
  const ref = useRef<HTMLCanvasElement>(null);
  const finish = () => {
    sessionStorage.setItem(SEEN, "1");
    setDone(true);
  };

  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    if (sessionStorage.getItem(SEEN) || window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
      return setDone(true);
    }

    const w = window.innerWidth;
    const h = window.innerHeight;
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    canvas.width = w * dpr;
    canvas.height = h * dpr;
    const c = canvas.getContext("2d")!;
    c.scale(dpr, dpr);
    const bank = paintSoil(w, h, dpr);

    const start = performance.now();
    let id = requestAnimationFrame(function step(now) {
      const t = Math.max(0, (now - start) / 1000);
      if (t >= END) return finish();
      frame(c, bank, w, h, dpr, t);
      id = requestAnimationFrame(step);
    });

    const skip = (e: KeyboardEvent) => e.key === "Escape" && finish();
    window.addEventListener("keydown", skip);
    return () => {
      cancelAnimationFrame(id);
      window.removeEventListener("keydown", skip);
    };
  }, []);

  if (done) return null;

  return (
    <div className="intro" aria-hidden="true" onClick={finish}>
      <canvas ref={ref} />
      <span className="intro-skip">Click to skip</span>
    </div>
  );
}
