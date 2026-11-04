export type Pattern = "dots" | "bigDots" | "diagonal" | "cross" | "lines";

export type Item = { name: string; reason: string; size: string; check?: boolean };

export type Layer = {
  id: string;
  title: string;
  total: string;
  gb: number;
  summary: string;
  color: string;
  darkText: boolean;
  pattern: Pattern;
  items: Item[];
};

// Illustrative scan. Sizes are typical of a developer's Mac, not a measurement.
export const layers: Layer[] = [
  {
    id: "projects",
    title: "Old project builds",
    total: "19.7 GB",
    gb: 19.7,
    summary: "Build folders in projects you have not touched for 45 days.",
    color: "#5A4636",
    darkText: false,
    pattern: "lines",
    items: [
      { name: "Pods · ios-app", reason: "Project untouched for 112 days. Run pod install to restore.", size: "1.7 GB" },
      { name: ".venv · scraper", reason: "Project untouched for 96 days. Recreate with python -m venv.", size: "1.5 GB", check: true },
      { name: "node_modules · client-portal", reason: "Project untouched for 88 days. Run npm install to restore.", size: "636 MB" },
      { name: ".next · storefront", reason: "Project untouched for 71 days. Rebuilt by next build.", size: "742 MB" },
    ],
  },
  {
    id: "packages",
    title: "Package caches",
    total: "5.2 GB",
    gb: 5.2,
    summary: "Downloads your package managers fetch again when needed.",
    color: "#6B8F5E",
    darkText: false,
    pattern: "cross",
    items: [
      { name: "npm cache", reason: "Downloaded packages. Fetched again when needed.", size: "2.6 GB" },
      { name: "Gradle caches", reason: "Downloaded packages. Fetched again when needed.", size: "470 MB" },
      { name: "node-gyp", reason: "Downloaded packages. Fetched again when needed.", size: "67 MB" },
    ],
  },
  {
    id: "caches",
    title: "App caches",
    total: "2.7 GB",
    gb: 2.7,
    summary: "Temporary files apps keep in your Library.",
    color: "#C49A3A",
    darkText: true,
    pattern: "dots",
    items: [
      { name: "Browser cache", reason: "App cache. The app rebuilds it on next launch.", size: "2.1 GB" },
      { name: "GeoServices", reason: "App cache. The app rebuilds it on next launch.", size: "67 MB" },
      { name: "com.apple.e5rt.e5bundlecache", reason: "System app cache. Usually safe, but macOS may be using it.", size: "30 MB", check: true },
    ],
  },
  {
    id: "developer",
    title: "Xcode & simulators",
    total: "2.3 GB",
    gb: 2.3,
    summary: "Build output and simulator caches Xcode regenerates.",
    color: "#5D6B78",
    darkText: false,
    pattern: "diagonal",
    items: [
      { name: "DerivedData · MyApp", reason: "Xcode build output. Xcode rebuilds it when you build.", size: "1.9 GB" },
      { name: "SDKExplicitPrecompiledModules", reason: "Xcode build output. Xcode rebuilds it when you build.", size: "312 MB" },
    ],
  },
  {
    id: "downloads",
    title: "Installers & backups",
    total: "325 MB",
    gb: 0.33,
    summary: "Disk images and packages you most likely already used.",
    color: "#8E9A92",
    darkText: false,
    pattern: "diagonal",
    items: [
      { name: "Cloudflare_WARP.pkg", reason: "Installer you most likely already used.", size: "153 MB", check: true },
      { name: "node-v24.pkg", reason: "Installer you most likely already used.", size: "94 MB", check: true },
    ],
  },
  {
    id: "leftovers",
    title: "Leftovers of deleted apps",
    total: "110 MB",
    gb: 0.11,
    summary: "Support files whose app is no longer installed.",
    color: "#A5533A",
    darkText: false,
    pattern: "bigDots",
    items: [
      { name: "com.adobe.dunamis", reason: "No installed app uses this identifier.", size: "105 MB", check: true },
      { name: "com.openai.atlas", reason: "No installed app uses this identifier.", size: "2 MB", check: true },
    ],
  },
  {
    id: "logs",
    title: "Logs",
    total: "40 MB",
    gb: 0.04,
    summary: "Log files older than two weeks.",
    color: "#CDB98A",
    darkText: true,
    pattern: "lines",
    items: [{ name: "DiagnosticReports", reason: "Old log files. Nothing reads them unless you are debugging.", size: "40 MB" }],
  },
];

export const seam = (x: number, y: number, i: number, flat: boolean) =>
  flat ? y : y + 3.2 * Math.sin(x / 15 + i * 1.7) + 1.4 * Math.sin(x / 5.5 + i);

export function layerPath(top: number, bottom: number, i: number, w: number, firstFlat: boolean, lastFlat: boolean) {
  const pts: string[] = [];
  for (let x = 0; x <= w; x += 4) pts.push(`${x},${seam(x, top, i, firstFlat).toFixed(1)}`);
  for (let x = w; x >= 0; x -= 4) pts.push(`${x},${seam(x, bottom, i + 1, lastFlat).toFixed(1)}`);
  return `M${pts.join("L")}Z`;
}
