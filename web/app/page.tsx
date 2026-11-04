import Image from "next/image";
import Hero from "@/components/Hero";
import { DOWNLOAD_URL, REPO_URL, VERSION } from "@/lib/config";

const guards = [
  {
    title: "It shows you first",
    body: "Every scan ends in a list. Items that rebuild themselves are ticked. Anything that could matter is marked Check first and left unticked.",
  },
  {
    title: "It refuses to touch your files",
    body: "Documents, Desktop, Pictures, Keychains and your SSH keys are off limits, whatever a rule says. Burrow only works inside caches, logs, developer folders and build output.",
  },
  {
    title: "It leaves running apps alone",
    body: "If an app is open, its cache is skipped. If anything inside an item changed after the scan, that item is skipped too.",
  },
  {
    title: "It keeps an undo for anything unusual",
    body: "Caches that rebuild are deleted at once. Everything else goes to the Trash, so you can put it back.",
  },
];

const places = [
  ["Old project builds", "node_modules, Pods, .next, target and .venv in projects you have not touched for 45 days. Activity comes from git and lockfile dates."],
  ["Package caches", "npm, Gradle, Cargo, Go, pnpm, Homebrew and the like. They download again when needed."],
  ["App caches", "The Caches folder in your Library. System caches are marked Check first."],
  ["Xcode & simulators", "DerivedData, simulator caches and debug symbols for iOS versions you no longer use."],
  ["Installers & backups", "Disk images and packages in Downloads older than 30 days, and old device backups."],
  ["Leftovers of deleted apps", "Support files whose app is gone, matched by bundle identifier against what is installed."],
  ["Logs", "Log files older than two weeks."],
];

const cli = `$ burrow clean
Dry run. Nothing was changed. Add --apply to clean.
  Freed now:  27.87 GB
  In Trash:   Zero KB  (empty Trash to reclaim)
  Items:      88 removed, 0 skipped`;

export default function Home() {
  return (
    <>
      <header className="bar">
        <a className="brand" href="#top" aria-label="Burrow home">
          <Image src="/icon.png" alt="" width={32} height={32} priority />
          <span>Burrow</span>
        </a>
        <nav aria-label="Sections">
          <a href="#safety">Safety</a>
          <a href="#places">What it finds</a>
          <a href="#cli">Command line</a>
          <a href={REPO_URL}>Source</a>
        </nav>
      </header>

      <main id="top">
        <Hero />

        <section className="band" id="safety">
          <h2 className="section-title">Nothing leaves without your say.</h2>
          <dl className="rows">
            {guards.map((g) => (
              <div key={g.title} className="row">
                <dt>{g.title}</dt>
                <dd>{g.body}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section className="band" id="places">
          <h2 className="section-title">Seven places it looks.</h2>
          <dl className="rows">
            {places.map(([t, b]) => (
              <div key={t} className="row">
                <dt>{t}</dt>
                <dd>{b}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section className="band" id="cli">
          <h2 className="section-title">Prefer the terminal?</h2>
          <div className="cli-grid">
            <p className="cli-copy">
              The same engine ships as <code>burrow</code>. It is a dry run unless you pass <code>--apply</code>, so you
              can look before you commit. Safe items only by default; add <code>--review</code> to include the rest.
            </p>
            <pre className="code" aria-label="Example output of burrow clean">
              {cli}
            </pre>
          </div>
        </section>

        <section className="download" id="download">
          <div className="download-inner">
            <h2 className="section-title">Get Burrow.</h2>
            <p className="lede">Free. Native Swift. Runs on your Mac and sends nothing anywhere.</p>
            <div className="cta-row">
              <a className="button" href={DOWNLOAD_URL} download>
                Download for Mac
              </a>
              <span className="meta">Version {VERSION}, macOS 14 or later, Apple silicon</span>
            </div>
            <p className="fine">
              Burrow is not notarized yet. The first time you open it, right-click the app and choose Open. For the
              fullest scan, allow Full Disk Access in System Settings.
            </p>
            <details className="source">
              <summary>Build it yourself</summary>
              <pre className="code">{`git clone ${REPO_URL}.git
cd burrow
scripts/bundle.sh`}</pre>
            </details>
          </div>
        </section>
      </main>

      <footer className="foot">
        <span>Burrow {VERSION}</span>
        <a href={REPO_URL}>Source on GitHub</a>
      </footer>
    </>
  );
}
