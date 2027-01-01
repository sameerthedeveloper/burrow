export type Pattern = "dots" | "bigDots" | "diagonal" | "cross" | "lines";

export type Item = { name: string; reason: string; mb: number; check?: boolean };

export type Layer = {
  id: string;
  title: string;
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
    summary: "Build folders in projects untouched for 45 days, judged by git and lockfile dates.",
    color: "#5A4636",
    darkText: false,
    pattern: "lines",
    items: [
      { name: "Pods in ios-app", reason: "Project untouched for 112 days. Run pod install to restore.", mb: 1700 },
      { name: ".venv in scraper", reason: "Project untouched for 96 days. Recreate with python -m venv.", mb: 1500, check: true },
      { name: ".next in storefront", reason: "Project untouched for 71 days. Rebuilt by next build.", mb: 742 },
      { name: "node_modules in client-portal", reason: "Project untouched for 88 days. Run npm install to restore.", mb: 636 },
    ],
  },
  {
    id: "packages",
    title: "Package caches",
    summary: "Downloads from npm, Gradle, Homebrew and others. Fetched again when needed.",
    color: "#6B8F5E",
    darkText: false,
    pattern: "cross",
    items: [
      { name: "npm cache", reason: "Downloaded packages. Fetched again when needed.", mb: 2600 },
      { name: "Gradle caches", reason: "Downloaded packages. Fetched again when needed.", mb: 470 },
      { name: "node-gyp", reason: "Downloaded packages. Fetched again when needed.", mb: 67 },
    ],
  },
  {
    id: "caches",
    title: "App caches",
    summary: "The Caches folder in your Library. System caches are left for you to check.",
    color: "#C49A3A",
    darkText: true,
    pattern: "dots",
    items: [
      { name: "Browser cache", reason: "App cache. The app rebuilds it on next launch.", mb: 2100 },
      { name: "GeoServices", reason: "App cache. The app rebuilds it on next launch.", mb: 67 },
      { name: "com.apple.e5rt.e5bundlecache", reason: "System app cache. Usually safe, but macOS may be using it.", mb: 30, check: true },
    ],
  },
  {
    id: "developer",
    title: "Xcode and simulators",
    summary: "DerivedData, simulator caches and old iOS debug symbols.",
    color: "#5D6B78",
    darkText: false,
    pattern: "diagonal",
    items: [
      { name: "DerivedData for MyApp", reason: "Xcode build output. Xcode rebuilds it when you build.", mb: 1900 },
      { name: "SDKExplicitPrecompiledModules", reason: "Xcode build output. Xcode rebuilds it when you build.", mb: 312 },
    ],
  },
  {
    id: "downloads",
    title: "Installers and backups",
    summary: "Installers older than 30 days, and old device backups.",
    color: "#8E9A92",
    darkText: true,
    pattern: "diagonal",
    items: [
      { name: "Cloudflare_WARP.pkg", reason: "Installer you most likely already used.", mb: 153, check: true },
      { name: "node-v24.pkg", reason: "Installer you most likely already used.", mb: 94, check: true },
    ],
  },
  {
    id: "leftovers",
    title: "Leftovers of deleted apps",
    summary: "Support files whose app is gone, matched by bundle identifier.",
    color: "#A5533A",
    darkText: false,
    pattern: "bigDots",
    items: [
      { name: "com.adobe.dunamis", reason: "No installed app uses this identifier.", mb: 105, check: true },
      { name: "com.openai.atlas", reason: "No installed app uses this identifier.", mb: 2, check: true },
    ],
  },
  {
    id: "logs",
    title: "Logs",
    summary: "Log files older than two weeks.",
    color: "#CDB98A",
    darkText: true,
    pattern: "lines",
    items: [
      { name: "DiagnosticReports", reason: "Old log files. Nothing reads them unless you are debugging.", mb: 40 },
    ],
  },
];

// Uneven top edge so each layer reads as ground, not a chart bar.
export const seam = (i: number) => {
  const pts = Array.from({ length: 41 }, (_, n) => {
    const x = n * 2.5;
    const y = 4 + 2.6 * Math.sin(n / 2.4 + i * 1.7) + 1.2 * Math.sin(n / 0.9 + i);
    return `${x}% ${y.toFixed(1)}px`;
  });
  return `polygon(${pts.join(",")}, 100% 100%, 0 100%)`;
};
