#!/usr/bin/env bash
# hack-in-a-box — shared logging/error helpers, sourced by hackinabox.
#
# Kept minimal for this block: only what the entry script's dispatch skeleton
# actually calls. Later sections add lib modules for shape resolution, box
# lifecycle, etc. — this file is not where those land.

# die MESSAGE...
# Prints MESSAGE to stderr prefixed with the program name and exits non-zero.
die() {
  echo "hackinabox: $*" >&2
  exit 1
}

# not_implemented SUBCOMMAND
# Fails honestly for a subcommand that exists in the dispatch surface but has
# no implementation yet, rather than silently succeeding or falling through.
not_implemented() {
  die "'$1' is not implemented yet"
}
