"use client";

import { useEffect, useRef, useState, type CSSProperties } from "react";
import { layers, seam, type Item, type Layer } from "@/lib/layers";

const size = (mb: number) => (mb >= 1000 ? `${(mb / 1000).toFixed(1)} GB` : `${mb} MB`);
const sum = (items: Item[]) => items.reduce((s, i) => s + i.mb, 0);
const all = layers.flatMap((l) => l.items);
const recommended = () => new Set(all.filter((i) => !i.check).map((i) => i.name));

// Rolls a number to its new value instead of jumping.
function useCount(value: number) {
  const [shown, setShown] = useState(value);
  const from = useRef(value);
  useEffect(() => {
    const start = performance.now();
    const begin = from.current;
    const time = window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 1 : 600;
    let frame = requestAnimationFrame(function step(now) {
      const t = Math.min(1, Math.max(0, (now - start) / time));
      from.current = Math.round(begin + (value - begin) * (1 - (1 - t) ** 3));
      setShown(from.current);
      if (t < 1) frame = requestAnimationFrame(step);
    });
    return () => cancelAnimationFrame(frame);
  }, [value]);
  return shown;
}

function Strata({
  left,
  freed,
  focus,
  onFocus,
}: {
  left: (l: Layer) => number;
  freed: number;
  focus: string | null;
  onFocus: (id: string | null) => void;
}) {
  return (
    <div className="strata" role="group" aria-label="Space found, one layer per kind of data">
      <div className="air" style={{ flexGrow: freed }} aria-hidden="true" />
      {layers.map((l, i) => {
        const mb = left(l);
        return (
          <button
            key={l.id}
            type="button"
            className={`layer p-${l.pattern}${l.darkText ? " dark-text" : ""}${mb ? "" : " gone"}`}
            style={{ flexGrow: mb, backgroundColor: l.color, clipPath: i || freed ? seam(i) : undefined }}
            aria-pressed={focus === l.id}
            data-dim={focus !== null && focus !== l.id}
            disabled={!mb}
            onClick={() => onFocus(focus === l.id ? null : l.id)}
          >
            <span className="layer-title">{l.title}</span>
            <span className="layer-size">{size(mb)}</span>
          </button>
        );
      })}
    </div>
  );
}

export default function Demo() {
  const [focus, setFocus] = useState<string | null>(null);
  const [checked, setChecked] = useState(recommended);
  const [removed, setRemoved] = useState<Set<string>>(new Set());

  const [leaving, setLeaving] = useState<Set<string>>(new Set());

  const present = (l: Layer) => l.items.filter((i) => !removed.has(i.name));
  const shown = layers.filter((l) => !focus || l.id === focus);
  const items = shown.flatMap(present);
  const picked = all.filter((i) => checked.has(i.name) && !removed.has(i.name));
  const trash = sum(picked.filter((i) => i.check));
  const gone = all.filter((i) => removed.has(i.name));
  const layer = layers.find((l) => l.id === focus);

  const pickedMb = useCount(sum(picked));

  const toggle = (name: string) => {
    const next = new Set(checked);
    if (!next.delete(name)) next.add(name);
    setChecked(next);
  };

  const remove = () => {
    const names = picked.map((i) => i.name);
    setLeaving(new Set(names));
    // Let the rows slide out before the ground sinks.
    setTimeout(() => {
      setRemoved(new Set([...removed, ...names]));
      setLeaving(new Set());
      setFocus(null);
    }, 350);
  };

  const reset = () => {
    setRemoved(new Set());
    setChecked(recommended());
    setFocus(null);
  };

  return (
    <figure className="demo" id="demo">
      <div className="window">
        <Strata left={(l) => sum(present(l))} freed={sum(gone)} focus={focus} onFocus={setFocus} />

        <div className="pane">
          <div className="pane-head">
            <div>
              <h2>{layer ? layer.title : "Everything found"}</h2>
              <p>{layer ? layer.summary : "Choose a layer to see what is in it."}</p>
            </div>
            {focus && (
              <button type="button" className="quiet" onClick={() => setFocus(null)}>
                Show all
              </button>
            )}
          </div>

          <ul className="items" key={focus ?? "all"} tabIndex={0} aria-label="Items found">
            {items.map((i, n) => (
              <li
                key={i.name}
                className={leaving.has(i.name) ? "leaving" : undefined}
                style={{ "--n": Math.min(n, 8) } as CSSProperties}
              >
                <label>
                  <input type="checkbox" checked={checked.has(i.name)} onChange={() => toggle(i.name)} />
                  <span className="item-text">
                    <span className="item-name">{i.name}</span>
                    {i.check && <span className="chip">Check first</span>}
                    <span className="item-reason">{i.reason}</span>
                  </span>
                  <span className="item-size">{size(i.mb)}</span>
                </label>
              </li>
            ))}
            {!items.length && <li className="empty">Nothing left here.</li>}
          </ul>

          <div className="action">
            <p aria-live="polite">
              <strong>
                {picked.length || !gone.length
                  ? `${picked.length} selected, ${size(sum(picked))}`
                  : `${size(sum(gone))} removed`}
              </strong>
              <span>
                {trash
                  ? `${size(trash)} goes to the Trash so you can restore it.`
                  : picked.length
                    ? "These rebuild themselves."
                    : "Nothing is selected."}
              </span>
            </p>
            {gone.length > 0 && (
              <button type="button" className="quiet" disabled={leaving.size > 0} onClick={reset}>
                Start over
              </button>
            )}
            <button type="button" className="remove" disabled={!picked.length || leaving.size > 0} onClick={remove}>
              Remove {size(pickedMb)}
            </button>
          </div>
        </div>
      </div>
      <figcaption>Try it. This is an example scan in your browser, so nothing on your Mac is touched.</figcaption>
    </figure>
  );
}
