"use client";

import Image from "next/image";
import { useEffect, useRef, useState } from "react";
import { DOWNLOAD_URL, REPO_URL } from "@/lib/config";

// In page order.
const sections = [
  ["demo", "Try it"],
  ["safety", "Safety"],
  ["intelligence", "Apple Intelligence"],
  ["cli", "Command line"],
] as const;

export default function Header() {
  const [active, setActive] = useState("");
  const [scrolled, setScrolled] = useState(false);
  const nav = useRef<HTMLElement>(null);
  const [mark, setMark] = useState({ x: 0, w: 0 });

  // The highlight slides to the active link, like the tab switcher in the app.
  useEffect(() => {
    const link = nav.current?.querySelector<HTMLElement>("[aria-current]");
    // With nothing active it fades out where it is.
    setMark((m) => (link ? { x: link.offsetLeft, w: link.offsetWidth } : { x: m.x, w: 0 }));
  }, [active]);

  // The section under the header is the one marked in the nav.
  useEffect(() => {
    const update = () => {
      setScrolled(window.scrollY > 24);
      const passed = sections.filter(([id]) => {
        const top = document.getElementById(id)?.getBoundingClientRect().top;
        return top !== undefined && top < window.innerHeight * 0.4;
      });
      // The hero demo starts high on the page, so nothing is marked until you scroll.
      setActive(window.scrollY < 80 ? "" : (passed.at(-1)?.[0] ?? ""));
    };
    update();
    window.addEventListener("scroll", update, { passive: true });
    window.addEventListener("resize", update);
    return () => {
      window.removeEventListener("scroll", update);
      window.removeEventListener("resize", update);
    };
  }, []);

  return (
    <header className={scrolled ? "bar floating" : "bar"}>
      <a className="brand" href="#top" aria-label="Burrow home">
        <Image src="/icon.png" alt="" width={30} height={30} priority />
        <span>Burrow</span>
      </a>
      <nav ref={nav} aria-label="Sections">
        <span
          className="nav-mark"
          aria-hidden="true"
          style={{ width: mark.w, transform: `translateX(${mark.x}px)`, opacity: mark.w ? 1 : 0 }}
        />
        {sections.map(([id, label]) => (
          <a key={id} href={`#${id}`} aria-current={active === id ? "true" : undefined}>
            {label}
          </a>
        ))}
        <a href={REPO_URL}>Source</a>
      </nav>
      <a className="bar-download" href={DOWNLOAD_URL} download>
        Download
      </a>
    </header>
  );
}
