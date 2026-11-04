// Set NEXT_PUBLIC_GITHUB_REPO in Vercel (owner/name) to point downloads at another repo.
export const REPO = process.env.NEXT_PUBLIC_GITHUB_REPO ?? "sameerthedeveloper/burrow";
export const VERSION = "0.1.0";
export const REPO_URL = `https://github.com/${REPO}`;
export const DOWNLOAD_URL = `${REPO_URL}/releases/latest/download/Burrow.dmg`;
