#!/usr/bin/env bash
# Build the Flutter web app on Vercel.
# Flutter is downloaded to $HOME/flutter when it is not installed yet.
set -euo pipefail

FLUTTER_DIR="${FLUTTER_DIR:-$HOME/flutter}"

if ! command -v flutter >/dev/null 2>&1; then
  if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
    git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$FLUTTER_DIR"
  fi
  export PATH="$FLUTTER_DIR/bin:$PATH"
fi

flutter --version
flutter config --enable-web

ARGS=(build web --release)
if [ -f .env ]; then
  ARGS+=(--dart-define-from-file=.env)
fi
# Vercel Environment Variables override / fill in values.
if [ -n "${SUPABASE_URL:-}" ]; then
  ARGS+=("--dart-define=SUPABASE_URL=${SUPABASE_URL}")
fi
if [ -n "${SUPABASE_ANON_KEY:-}" ]; then
  ARGS+=("--dart-define=SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}")
fi
if [ -n "${RATES_API_URL:-}" ]; then
  ARGS+=("--dart-define=RATES_API_URL=${RATES_API_URL}")
fi

flutter pub get
flutter "${ARGS[@]}"
