"use client";

import { useId, useState } from "react";
import { DOWNLOAD_URL, VERSION } from "@/lib/config";
import { layerPath, layers, type Layer } from "@/lib/layers";

const W = 300;
const H = 640;
const MIN = 46;

function Tile({ id, kind, color }: { id: string; kind: Layer["pattern"]; color: string }) {
  switch (kind) {
    case "dots":
      return (
        <pattern id={id} width="10" height="10" patternUnits="userSpaceOnUse">
          <circle cx="2.5" cy="2.5" r="1.2" fill={color} />
          <circle cx="7.5" cy="7.5" r="1.2" fill={color} />
        </pattern>
      );
    case "bigDots":
      return (
        <pattern id={id} width="18" height="18" patternUnits="userSpaceOnUse">
          <circle cx="4" cy="4" r="2.3" fill={color} />
          <circle cx="13" cy="13" r="2.3" fill={color} />
        </pattern>
      );
    case "diagonal":
      return (
        <pattern id={id} width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
          <line x1="0" y1="0" x2="0" y2="12" stroke={color} strokeWidth="1.2" />
        </pattern>
      );
    case "cross":
      return (
        <pattern id={id} width="12" height="12" patternUnits="userSpaceOnUse">
          <path d="M0 0L12 12M12 0L0 12" stroke={color} strokeWidth="1.1" />
        </pattern>
      );
    case "lines":
      return (
        <pattern id={id} width="10" height="8" patternUnits="userSpaceOnUse">
          <line x1="0" y1="5" x2="10" y2="5" stroke={color} strokeWidth="1.1" />
        </pattern>
      );
  }
}

const KINDS: Layer["pattern"][] = ["dots", "bigDots", "diagonal", "cross", "lines"];

function Patterns({ uid }: { uid: string }) {
  return (
    <defs>
      {KINDS.map((k) => (
        <Tile key={`${k}L`} id={`${uid}-${k}-L`} kind={k} color="rgba(255,255,255,.17)" />
      ))}
      {KINDS.map((k) => (
        <Tile key={`${k}D`} id={`${uid}-${k}-D`} kind={k} color="rgba(0,0,0,.16)" />
      ))}
    </defs>
  );
}

const patternId = (uid: string, l: Layer) => `${uid}-${l.pattern}-${l.darkText ? "D" : "L"}`;

function Strata({ selected, onSelect }: { selected: string | null; onSelect: (id: string | null) => void }) {
  const uid = useId().replace(/:/g, "");
  const totalGb = layers.reduce((s, l) => s + l.gb, 0);
  const free = H - MIN * layers.length;
  let y = 0;
  const placed = layers.map((l, i) => {
    const h = MIN + (free * l.gb) / totalGb;
    const top = y;
    y += h;
    return { l, i, top, bottom: y };
  });

  return (
    <svg className="strata" viewBox={`0 0 ${W} ${H}`} role="group" aria-label="A cross-section of a Mac's disk, one layer per kind of removable data">
      <Patterns uid={uid} />
      {placed.map(({ l, i, top, bottom }) => {
        const d = layerPath(top, bottom, i, W, i === 0, i === layers.length - 1);
        const textFill = l.darkText ? "#232A25" : "#fff";
        return (
          <g
            key={l.id}
            className="layer"
            role="button"
            tabIndex={0}
            aria-pressed={selected === l.id}
            aria-label={`${l.title}, ${l.total}`}
            onClick={() => onSelect(selected === l.id ? null : l.id)}
            onKeyDown={(e) => {
              if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                onSelect(selected === l.id ? null : l.id);
              }
            }}
          >
            <path className="shape" d={d} fill={l.color} />
            <path d={d} fill={`url(#${patternId(uid, l)})`} pointerEvents="none" />
            <path className="hover" d={d} fill="#fff" pointerEvents="none" />
            <text x="16" y={top + (bottom - top) / 2 - 3} fill={textFill} className="layer-title">
              {l.title}
            </text>
            <text x="16" y={top + (bottom - top) / 2 + 17} fill={textFill} className="layer-size">
              {l.total}
            </text>
          </g>
        );
      })}
      {placed.map(({ l, i, top, bottom }) =>
        selected === l.id ? (
          <path
            key={`sel-${l.id}`}
            className="selected-edge"
            d={layerPath(top, bottom, i, W, i === 0, i === layers.length - 1)}
            fill="none"
            pointerEvents="none"
          />
        ) : null,
      )}
    </svg>
  );
}

function Detail({ layer }: { layer: Layer | null }) {
  if (!layer) {
    return (
      <div className="detail" key="all">
        <h2 className="detail-title">Everything found</h2>
        <p className="detail-sub">30.4 GB across seven layers. Choose a layer to see what is in it.</p>
      </div>
    );
  }
  return (
    <div className="detail" key={layer.id}>
      <h2 className="detail-title">{layer.title}</h2>
      <p className="detail-sub">{layer.summary}</p>
      <ul className="items">
        {layer.items.map((it) => (
          <li key={it.name}>
            <div>
              <span className="item-name">{it.name}</span>
              {it.check && <span className="chip">Check first</span>}
              <p className="item-reason">{it.reason}</p>
            </div>
            <span className="item-size">{it.size}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}

export default function Hero() {
  const [selected, setSelected] = useState<string | null>("projects");
  const layer = layers.find((l) => l.id === selected) ?? null;

  return (
    <section className="hero">
      <div className="hero-copy">
        <h1>Find what your Mac no longer needs.</h1>
        <p className="lede">
          Burrow looks through caches, build folders and the leftovers of apps you deleted. You review every item before
          anything is removed.
        </p>
        <div className="cta-row">
          <a className="button" href={DOWNLOAD_URL} download>
            Download for Mac
          </a>
          <span className="meta">Version {VERSION}, macOS 14 or later, Apple silicon</span>
        </div>
        <Detail layer={layer} />
        <p className="sample-note">Example scan from a developer&rsquo;s Mac. Your numbers will differ.</p>
      </div>
      <div className="strata-wrap">
        <Strata selected={selected} onSelect={setSelected} />
      </div>
    </section>
  );
}
