#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Builds Zutsumi with the facts the About screen shows, read from git:
# the commit it was built from, that commit's date, and the project's
# author. Nothing personal is stored in the code; it comes from git at
# build time.
#
# The author is the git setting "zutsumi.author" if you set one (it stays in
# your own .git/config and is never committed), for example
#   git config zutsumi.author "your-name"
# and otherwise whoever made the repository's first commit.
#
# Usage, from the repository's top folder:
#   tool/build.sh apk          # Android release APK (release is the default)
#   tool/build.sh linux        # Linux desktop release
#   tool/build.sh apk --debug  # extra flags go on to "flutter build"
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: tool/build.sh apk|linux [flutter build flags]" >&2
  exit 1
fi
target="$1"
shift

commit="$(git log -1 --format=%h)"
# Mark builds with uncommitted changes, so the stamp never lies.
if [ -n "$(git status --porcelain)" ]; then
  commit="$commit+changes"
fi
commit_date="$(git log -1 --format=%cI)"
# "ippo.author" is the same setting under the app's earlier name. The
# first commit is found without a pipe, which "pipefail" would stop on.
first_commit="$(git rev-list --max-parents=0 HEAD | tail -n 1)"
author="$(git config --get zutsumi.author \
  || git config --get ippo.author \
  || git log -1 --format=%an "$first_commit")"

# Say which key signs an Android build, so a test build is never shared
# by mistake. See "Signing a release" in docs/development-setup.md.
if [ "$target" = "apk" ] || [ "$target" = "appbundle" ]; then
  if [ -n "${ZUTSUMI_KEY_PROPERTIES:-}" ] && [ -f "$ZUTSUMI_KEY_PROPERTIES" ]; then
    echo "Signing with the release key named in \$ZUTSUMI_KEY_PROPERTIES."
  elif [ -f android/key.properties ]; then
    echo "Signing with the release key named in android/key.properties."
  else
    echo "No release key found: signing with the debug key. Fine for testing;"
    echo "do not share this build. See docs/development-setup.md."
  fi
fi

flutter build "$target" \
  --dart-define=ZUTSUMI_COMMIT="$commit" \
  --dart-define=ZUTSUMI_COMMIT_DATE="$commit_date" \
  --dart-define=ZUTSUMI_AUTHOR="$author" \
  "$@"
