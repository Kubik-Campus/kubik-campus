#!/usr/bin/env bash
# Vercel runs this in web/ before a build: exit 0 skips it, exit 1 builds.
# When the comparison is not possible, we build.
repo="${WEB_REPO_URL:-https://github.com/Kubik-Campus/kubik-campus}"

if [ "$VERCEL_ENV" = "production" ]; then
  base="HEAD^" # pull requests are squashed, so one commit is the whole change
else
  # The whole branch, not only its last commit.
  git fetch --quiet --depth=1 "$repo" main || exit 1
  base="FETCH_HEAD"
fi

git diff --quiet "$base" HEAD -- . || exit 1
echo "No changes in web/, the build is skipped."
