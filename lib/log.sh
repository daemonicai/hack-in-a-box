#!/usr/bin/env bash
# hack-in-a-box — shared logging/error helpers, sourced by hackinabox.

# die MESSAGE...
# Prints MESSAGE to stderr prefixed with the program name and exits non-zero.
die() {
  echo "hackinabox: $*" >&2
  exit 1
}
