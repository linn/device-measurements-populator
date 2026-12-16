#!/bin/bash
# Uploads coverage/lcov.info to Codecov. The figure is informational: a failed upload only warns, but a
# missing report fails, so an empty run can never look like success. Without CODECOV_TOKEN it skips.
set -e
cd "${0%/*}" # ensure cwd is script dir

if [ -z "${CODECOV_TOKEN:-}" ]; then
  echo "coverage upload skipped: CODECOV_TOKEN is not set"
  exit 0
fi

[ -s ../coverage/lcov.info ] \
  || { echo "coverage/lcov.info is missing or empty - the test run did not write a coverage report" >&2; exit 1; }

# A pinned release verified against a committed key (never fetched from the uploader host, which could
# not vouch for its own binary), as linn-web-app's scripts/ci-install.sh does.
CODECOV_VERSION=v0.8.0
CODECOV_FINGERPRINT=27034E7FDB850E0BBC2C62FF806BB28AED779869
CODECOV_KEY="$(pwd)/codecov-public-key.asc"
CODECOV_DIR=$(mktemp -d)
trap 'rm -rf "$CODECOV_DIR"' EXIT

upload () {
  cd "$CODECOV_DIR"
  for f in codecov codecov.SHA256SUM codecov.SHA256SUM.sig; do
    curl -fsSL --retry 3 --retry-all-errors "https://uploader.codecov.io/${CODECOV_VERSION}/linux/$f" -o "$f"
  done
  export GNUPGHOME="$CODECOV_DIR/gnupg"
  mkdir -m 700 "$GNUPGHOME"
  gpg --batch --quiet --import "$CODECOV_KEY"
  gpg --batch --with-colons --fingerprint | grep -q "^fpr:::::::::${CODECOV_FINGERPRINT}:" \
    || { echo "scripts/codecov-public-key.asc is not the Codecov key $CODECOV_FINGERPRINT" >&2; exit 1; }
  gpg --batch --verify codecov.SHA256SUM.sig codecov.SHA256SUM
  sha256sum -c codecov.SHA256SUM
  chmod 0755 codecov
  ./codecov upload-process -t "$CODECOV_TOKEN" -f "$OLDPWD/../coverage/lcov.info"
}

# Subshell so a failure (including an unverifiable download) warns instead of failing the build.
(upload) || echo "WARNING: coverage upload failed; the figure is informational, so the build continues" >&2
