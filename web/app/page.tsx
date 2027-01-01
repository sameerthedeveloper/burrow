import Header from "@/components/Header";
import Hero from "@/components/Hero";
import Intro from "@/components/Intro";
import { DOWNLOAD_URL, REPO_URL, VERSION } from "@/lib/config";

const guards = [
  {
    title: "It shows you first",
    body: "Every scan ends in a list. Items that rebuild themselves are ticked. Anything that could matter is marked Check first and left unticked.",
  },
  {
    title: "It refuses to touch your files",
    body: "Pictures, Keychains, Mail and your SSH keys are off limits, whatever a rule says. In Documents, the only thing it can remove is build output such as node_modules, never your source.",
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

const aiFeatures = [
  "Siri",
  "Writing Tools",
  "Genmoji",
  "Image Playground",
  "Mail, Messages and Safari summaries",
  "Notification summaries",
  "Photos Clean Up",
  "Xcode code completion",
];

const cli = `$ burrow clean
Dry run. Nothing was changed. Add --apply to clean.
  Freed now:  27.87 GB
  In Trash:   Zero KB  (empty Trash to reclaim)
  Items:      88 removed, 0 skipped`;

export default function Home() {
  return (
    <>
      <Intro />
      <Header />

      <main id="top">
        <Hero />

        <section className="band" id="safety">
          <h2 className="section-title">Nothing leaves without your say.</h2>
          <dl className="guards">
            {guards.map((g) => (
              <div key={g.title}>
                <dt>{g.title}</dt>
                <dd>{g.body}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section className="band" id="intelligence">
          <div className="split">
            <div>
              <h2 className="section-title">Not using Apple Intelligence? Take the space back.</h2>
              <p className="copy">
                Burrow shows how much disk its models take, deletes them, and opens a profile that keeps macOS from
                downloading them again. You approve it in System Settings, and removing it there undoes the lock.
              </p>
              <p className="copy">
                Keep anything you still use. Models are deleted outright, not sent to the Trash. Features depend on your
                version of macOS.
              </p>
            </div>
            <ul className="features" aria-label="Features you can turn off">
              {aiFeatures.map((f) => (
                <li key={f}>{f}</li>
              ))}
            </ul>
          </div>
        </section>

        <section className="band" id="cli">
          <h2 className="section-title">Prefer the terminal?</h2>
          <div className="cli-grid">
            <p className="cli-copy">
              The same engine runs as <code>burrow</code>, which you get by building from source. It is a dry run unless you pass <code>--apply</code>, so you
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
              <span className="meta">Version {VERSION}, macOS 14 or later, Apple silicon or Intel</span>
            </div>
            <p className="fine">
              Burrow is not notarized yet, so macOS blocks it the first time. Open it once, then go to System Settings,
              Privacy &amp; Security, and choose Open Anyway. For the fullest scan, allow Full Disk Access there too.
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
