# Burrow

A native Swift Mac cleaner that shows its work. Finds caches, stale project build folders and leftovers of deleted apps, and removes nothing until you review it.

- `Sources/BurrowCore`: scanner, rules and the safety guard every removal passes through; `AppleIntelligence/` turns off Apple Intelligence and deletes its models (adapted from [RemoveMacAI](https://github.com/omlahore/RemoveMacAI), MIT; see `THIRD-PARTY-NOTICES.md`)
- `Sources/burrow`: command line tool (`burrow scan`, `burrow clean`, `burrow ai`; dry run by default)
- `Sources/BurrowApp`: SwiftUI app
- `web/`: Next.js landing page
- `scripts/bundle.sh`: builds `Burrow.app`; `scripts/make_icon.swift` redraws the icon

## Build

```bash
scripts/bundle.sh
open Burrow.app
```

## Deploy the landing page on Vercel

1. In Vercel choose Add New, Project, and import this GitHub repo.
2. Set **Root Directory** to `web`. Vercel detects Next.js; leave the build settings alone.
3. Deploy. Every push to `main` redeploys.

The download button points at `https://github.com/<repo>/releases/latest/download/Burrow.dmg`. To publish it:

```bash
scripts/make_dmg.sh
cp dist/Burrow-0.2.0.dmg Burrow.dmg
gh release create v0.2.0 Burrow.dmg --title "Burrow 0.2.0"
```

The release link works for visitors only when the repo is public. Set `NEXT_PUBLIC_GITHUB_REPO` (owner/name) in Vercel to point downloads at a different public repo.
