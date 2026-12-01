#!/usr/bin/env bash
# Builds the latest commit on main and switches the live site to it.
# Run by lamor-deploy.timer as user lamorweb. "lamor-deploy --force" rebuilds the current commit.
set -euo pipefail
umask 022

HOME_DIR=/srv/lamor-web
REPO=$HOME_DIR/repo
RELEASES=$HOME_DIR/releases
CURRENT=$HOME_DIR/current
SHA_FILE=$HOME_DIR/deployed-sha
KEEP=3

cd "$REPO"
git fetch --quiet origin main
new=$(git rev-parse origin/main)
old=$(cat "$SHA_FILE" 2>/dev/null || true)
if [ "$new" = "$old" ] && [ "${1:-}" != "--force" ]; then
  exit 0
fi

echo "Building ${new:0:7} (live: ${old:0:7})"
git reset --hard --quiet "$new"
git clean -fdq -e node_modules
git lfs pull
npm ci --no-audit --no-fund --loglevel=error
SITE_URL=${SITE_URL:-https://lamor.fer.hr} BASE_PATH=/ npm run build
BASE_PATH=/ node scripts/check-dist.mjs

dest=$RELEASES/$new
rm -rf "$dest"
mv dist "$dest"
ln -sfn "$dest" "$CURRENT.tmp"
mv -T "$CURRENT.tmp" "$CURRENT"
echo "$new" > "$SHA_FILE"
echo "Live: ${new:0:7}"

# Keep the newest $KEEP releases for a quick rollback (ln -sfn releases/<sha> current).
ls -1dt "$RELEASES"/*/ | tail -n +$((KEEP + 1)) | xargs -r rm -rf
