import Demo from "@/components/Demo";
import { DOWNLOAD_URL, VERSION } from "@/lib/config";

export default function Hero() {
  return (
    <section className="hero">
      <div className="hero-copy">
        <h1>Find what your Mac no longer needs.</h1>
        <div>
          <p className="lede">
            Burrow looks through caches, build folders and the leftovers of apps you deleted. You review every item
            before anything is removed.
          </p>
          <div className="cta-row">
            <a className="button" href={DOWNLOAD_URL} download>
              Download for Mac
            </a>
            <span className="meta">
              Version {VERSION}, free
              <br />
              macOS 14 or later, Apple silicon or Intel
            </span>
          </div>
        </div>
      </div>
      <Demo />
    </section>
  );
}
