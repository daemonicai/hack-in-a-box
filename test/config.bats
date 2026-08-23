#!/usr/bin/env bats
# lib/config.sh — generated settings.json/mcp.json from a resolved shape
# (block 4.4). Runs entirely against scratch shape files under a fake
# $HOME; never touches the real ~/.hackinabox and never invokes docker.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"

  # $1 is always repo_root, $2 the box name, further args as needed. Every
  # script sources the three lib files under test in the order hackinabox
  # and lib/config.sh's own header assume: log, shape, config.
  load_libs='
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    source "$1/lib/config.sh"'

  dir_script="$load_libs"'
    hib_config_dir "$2"'

  settings_path_script="$load_libs"'
    hib_config_settings_path "$2"'

  mcp_path_script="$load_libs"'
    hib_config_mcp_path "$2"'

  container_dir_script="$load_libs"'
    hib_config_container_dir'

  settings_container_path_script="$load_libs"'
    hib_config_settings_container_path'

  mcp_container_path_script="$load_libs"'
    hib_config_mcp_container_path'

  known_hosts_path_script="$load_libs"'
    hib_config_known_hosts_path "$2"'

  known_hosts_container_path_script="$load_libs"'
    hib_config_known_hosts_container_path'

  gitconfig_path_script="$load_libs"'
    hib_config_gitconfig_path "$2"'

  gitconfig_container_path_script="$load_libs"'
    hib_config_gitconfig_container_path'

  copy_script="$load_libs"'
    hib_config_copy "$2" "$3"'

  # $2 is the box to resolve first (empty string skips resolving
  # entirely); $3 is the box hib_config_mcp_json is then called with. The
  # two differ in the mismatch tests below.
  mcp_json_script="$load_libs"'
    if [[ -n "$2" ]]; then hib_shape_resolve "$2"; fi
    hib_config_mcp_json "$3"'

  generate_script="$load_libs"'
    hib_config_generate "$2"
    printf "SETTINGS_PATH=%s\n" "$(hib_config_settings_path "$2")"
    printf "MCP_PATH=%s\n" "$(hib_config_mcp_path "$2")"'

  # A PATH with every tool lib/config.sh needs EXCEPT jq, for the
  # missing-jq regression tests below. Built from symlinks rather than
  # trusting a bare "PATH=/nonexistent" (which would also break mkdir,
  # mv, mktemp... and mask exactly the failure these tests target).
  no_jq_bin="$BATS_TEST_TMPDIR/no-jq-bin"
  mkdir -p "$no_jq_bin"
  for tool in mkdir chmod rm mv mktemp dirname cat printf env bash sh; do
    real=$(command -v "$tool" || true)
    [ -n "$real" ] && ln -sf "$real" "$no_jq_bin/$tool"
  done
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

config_dir() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $dir_script" _ "$repo_root" "$1"; }
settings_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $settings_path_script" _ "$repo_root" "$1"; }
mcp_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $mcp_path_script" _ "$repo_root" "$1"; }
container_dir() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $container_dir_script" _ "$repo_root"; }
settings_container_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $settings_container_path_script" _ "$repo_root"; }
mcp_container_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $mcp_container_path_script" _ "$repo_root"; }
known_hosts_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $known_hosts_path_script" _ "$repo_root" "$1"; }
known_hosts_container_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $known_hosts_container_path_script" _ "$repo_root"; }
gitconfig_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $gitconfig_path_script" _ "$repo_root" "$1"; }
gitconfig_container_path() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $gitconfig_container_path_script" _ "$repo_root"; }
copy() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $copy_script" _ "$repo_root" "$1" "$2"; }
mcp_json() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $mcp_json_script" _ "$repo_root" "$1" "$2"; }
generate() { run env HOME="$scratch_home" bash -c "set -euo pipefail; $generate_script" _ "$repo_root" "$1"; }
generate_without_jq() {
  run env -i HOME="$scratch_home" PATH="$no_jq_bin" bash -c "set -euo pipefail; $generate_script" _ "$repo_root" "$1"
}

# --- hib_config_dir / *_path ------------------------------------------------

@test "hib_config_dir sits under ~/.hackinabox/run/<box>, not boxes/" {
  config_dir "mybox"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/run/mybox" ]
}

@test "hib_config_dir validates the box name the same way hib_shape_file does" {
  config_dir "../../etc"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "hib_config_settings_path is <dir>/settings.json" {
  settings_path "mybox"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/run/mybox/settings.json" ]
}

@test "hib_config_known_hosts_path is <dir>/known_hosts" {
  known_hosts_path "mybox"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/run/mybox/known_hosts" ]
}

@test "hib_config_gitconfig_path is <dir>/gitconfig" {
  gitconfig_path "mybox"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/run/mybox/gitconfig" ]
}

@test "hib_config_mcp_path is <dir>/mcp.json" {
  mcp_path "mybox"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/run/mybox/mcp.json" ]
}

# --- container paths: ADR-0004's fixed literals, owned in code -------------
#
# grep -rn '/run/hackinabox' used to return three hits, all of them
# comments -- nothing in executable code produced either path, so section
# 5 had no way to build its mount arguments except by writing the literal
# lib/shape.sh's invariant forbids. These pin the literals directly, and
# that they do NOT vary with the box (unlike every host-path accessor
# above). hib_config_container_dir is the ONE place the mount point itself
# is written; the two file accessors compose from it rather than repeating
# it (remediation, section 5 — see docs/near-misses.md #9).

@test "hib_config_container_dir is the ADR-0004 mount point constant" {
  container_dir
  [ "$status" -eq 0 ]
  [ "$output" = "/run/hackinabox" ]
}

@test "hib_config_settings_container_path is <container_dir>/settings.json" {
  settings_container_path
  [ "$status" -eq 0 ]
  [ "$output" = "/run/hackinabox/settings.json" ]
}

@test "hib_config_mcp_container_path is <container_dir>/mcp.json" {
  mcp_container_path
  [ "$status" -eq 0 ]
  [ "$output" = "/run/hackinabox/mcp.json" ]
}

@test "hib_config_known_hosts_container_path is <container_dir>/known_hosts" {
  known_hosts_container_path
  [ "$status" -eq 0 ]
  [ "$output" = "/run/hackinabox/known_hosts" ]
}

@test "hib_config_gitconfig_container_path is <container_dir>/gitconfig" {
  gitconfig_container_path
  [ "$status" -eq 0 ]
  [ "$output" = "/run/hackinabox/gitconfig" ]
}

# --- hib_config_mcp_json's contract: it must know which box it renders -----
#
# Regression for the supervisor's finding: what protected this function was
# `set -u` on a never-declared array, an accident rather than a check.
# Forced both directions against the pre-fix code before writing these: no
# prior hib_shape_resolve at all died on an unbound variable with no
# diagnostic naming the problem; arrays declared but empty (what any prior
# resolve of an MCP-less box leaves behind) returned exit 0 with a
# plausible, valid, wrong document.

@test "hib_config_mcp_json with no prior resolve dies naming the box" {
  mcp_json "" "mybox"
  [ "$status" -ne 0 ]
  [[ "$output" == *"mybox"* ]]
}

@test "hib_config_mcp_json for a box other than the one last resolved dies naming both" {
  mkdir -p "$scratch_home/proj"
  write_shape "boxa" 'project="$HOME/proj"
host_mcp=( "a=http://host.docker.internal:1/mcp" )'
  write_shape "boxb" 'project="$HOME/proj"'
  mcp_json "boxa" "boxb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"boxb"* ]]
  [[ "$output" == *"boxa"* ]]
}

@test "hib_config_mcp_json for the box that was actually resolved succeeds" {
  write_shape "mybox" 'project="$HOME/proj"
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )'
  mcp_json "mybox" "mybox"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers | keys | join(",")' <<<"$output"
  [ "$output" = "xcode" ]
}

# --- hib_config_generate: settings.json --------------------------------------

@test "generate writes skipDangerousModePermissionPrompt=true as settings.json" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -c . "$scratch_home/.hackinabox/run/mybox/settings.json"
  [ "$status" -eq 0 ]
  [ "$output" = '{"skipDangerousModePermissionPrompt":true}' ]
}

@test "generate produces valid JSON, verified by jq, not just non-empty output" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  run jq empty "$scratch_home/.hackinabox/run/mybox/settings.json"
  [ "$status" -eq 0 ]
  run jq empty "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$status" -eq 0 ]
}

# --- hib_config_generate: mcp.json -------------------------------------------

@test "generate: a box declaring no host_mcp gets an empty mcpServers object" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -c '.mcpServers' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$status" -eq 0 ]
  [ "$output" = "{}" ]
}

@test "generate: one declared host_mcp entry becomes one http mcpServers entry" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers.xcode.type' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = "http" ]
  run jq -r '.mcpServers.xcode.url' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = "http://host.docker.internal:8765/mcp" ]
}

@test "generate: every declared host_mcp entry is present, none dropped" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "one=http://host.docker.internal:1111/mcp" "two=http://host.docker.internal:2222/mcp" )
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers | keys | sort | join(",")' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = "one,two" ]
}

@test "generate: a name/url containing quotes and backslashes is escaped, not corrupted" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "weird=http://host.docker.internal:9/x?a=\"quoted\"&b=\\backslash" )
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq empty "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers.weird.url' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = 'http://host.docker.internal:9/x?a="quoted"&b=\backslash' ]
}

@test "generate: the URL is carried through verbatim, this module does not rewrite host.docker.internal" {
  # 4.4 owns the generation mechanism. Per ADR-0003, host_mcp entries
  # carry the full host.docker.internal URL from the shape file, so there
  # is no translation step to own. This pins that this module treats the
  # declared URL as opaque text by design.
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "svc=https://not-even-a-real-scheme.example/path" )
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers.svc.url' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = "https://not-even-a-real-scheme.example/path" ]
}

# --- hib_config_generate: known_hosts (section 6, ssh_agent=yes only) -------

@test "generate: known_hosts is NOT written when ssh_agent is not declared" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ ! -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]
}

@test "generate: known_hosts is written when ssh_agent=yes" {
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]
}

@test "generate: known_hosts is empty-but-present when the host has none" {
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]
  [ -z "$(cat -- "$scratch_home/.hackinabox/run/mybox/known_hosts")" ]
}

@test "generate: known_hosts carries the host's \$HOME/.ssh/known_hosts content verbatim" {
  mkdir -p "$scratch_home/.ssh"
  printf 'github.com ssh-ed25519 AAAAC3host-key\n' >"$scratch_home/.ssh/known_hosts"
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run cat -- "$scratch_home/.hackinabox/run/mybox/known_hosts"
  [ "$output" = "github.com ssh-ed25519 AAAAC3host-key" ]
}

@test "generate: a stale known_hosts from an earlier start is removed once ssh_agent is no longer declared" {
  # Mirrors "generate: a stale gitconfig from an earlier start is removed
  # once the host file is gone" (:419) — the property under test is about
  # a SECOND generation, not a first. The now-passing ":299" generates
  # once on a clean scratch home and can never reach the state this test
  # exercises (DEVLOG section 3).
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]

  # Positive control: delete a file generate always writes regardless of
  # ssh_agent, so its reappearance after the second run proves this was a
  # genuine regeneration rather than an aborted one silently leaving the
  # first run's files untouched.
  rm -- "$scratch_home/.hackinabox/run/mybox/mcp.json"

  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/mcp.json" ]
  [ ! -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]
}

# --- hib_config_copy: byte-exact atomic copy ---------------------------------

@test "hib_config_copy reproduces the source content byte-for-byte" {
  # No trailing newline: a fixture that already ends in exactly one
  # newline round-trips identically through hib_config_write's printf
  # '%s\n' normalisation, so it cannot tell byte-exact from normalised.
  local src="$BATS_TEST_TMPDIR/src-gitconfig"
  printf '[user]\n\tname = Rendle\n\temail = rendle@gmail.com' >"$src"
  local dest="$scratch_home/.hackinabox/run/mybox/gitconfig"
  copy "$src" "$dest"
  [ "$status" -eq 0 ]
  cmp -s "$src" "$dest"
}

@test "hib_config_copy does not append a trailing newline hib_config_write would" {
  # hib_config_write's printf '%s\n' normalises every caller's content —
  # exactly what this sibling primitive exists to avoid. Pin it directly:
  # a source with no trailing newline stays that way.
  local src="$BATS_TEST_TMPDIR/src-no-newline"
  printf '[user]\n\tname = Rendle' >"$src"
  local dest="$scratch_home/.hackinabox/run/mybox/gitconfig"
  copy "$src" "$dest"
  [ "$status" -eq 0 ]
  [ "$(wc -c <"$src")" = "$(wc -c <"$dest")" ]
}

@test "hib_config_copy leaves dest's original content untouched when the final rename fails" {
  local src="$BATS_TEST_TMPDIR/src-gitconfig"
  printf '[user]\n\tname = New\n' >"$src"
  local target_dir="$scratch_home/.hackinabox/run/mybox"
  local dest="$target_dir/gitconfig"
  mkdir -p "$target_dir"
  printf 'ORIGINAL\n' >"$dest"

  local fakebin="$BATS_TEST_TMPDIR/fake-mv-bin"
  mkdir -p "$fakebin"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakebin/mv"
  chmod +x "$fakebin/mv"

  run env HOME="$scratch_home" PATH="$fakebin:$PATH" bash -c "set -euo pipefail; $load_libs
    hib_config_copy \"\$2\" \"\$3\"" _ "$repo_root" "$src" "$dest"

  [ "$status" -ne 0 ]
  run cat "$dest"
  [ "$output" = "ORIGINAL" ]
}

# --- hib_config_generate: gitconfig (session-git-access spec) --------------
# Unconditional -- unlike known_hosts, NOT gated on ssh_agent=yes, and an
# absent host file writes no file at all (not an empty one).

@test "generate: gitconfig is written when the host has one, WITHOUT ssh_agent declared" {
  printf '[user]\n\tname = Rendle\n\temail = rendle@gmail.com\n' >"$scratch_home/.gitconfig"
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/gitconfig" ]
}

@test "generate: gitconfig content matches the host's ~/.gitconfig byte-for-byte" {
  # No trailing newline, deliberately: hib_config_write's printf '%s\n'
  # round-trip (every caller feeding it $(cat ...), which strips trailing
  # newlines) would ADD one back here, so a fixture that already ends in
  # a single newline cannot tell a byte-exact copy from a normalised one.
  printf '[user]\n\tname = Rendle\n\temail = rendle@gmail.com\n[core]\n\teditor = vim' >"$scratch_home/.gitconfig"
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  cmp -s "$scratch_home/.gitconfig" "$scratch_home/.hackinabox/run/mybox/gitconfig"
}

@test "generate: an absent host ~/.gitconfig writes NO file (not an empty one)" {
  write_shape "mybox" 'project="$HOME/proj"'
  [ ! -e "$scratch_home/.gitconfig" ]
  generate "mybox"
  [ "$status" -eq 0 ]
  [ ! -e "$scratch_home/.hackinabox/run/mybox/gitconfig" ]
}

@test "generate: a stale gitconfig from an earlier start is removed once the host file is gone" {
  printf '[user]\n\tname = Old\n' >"$scratch_home/.gitconfig"
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  [ -e "$scratch_home/.hackinabox/run/mybox/gitconfig" ]

  rm -- "$scratch_home/.gitconfig"
  generate "mybox"
  [ "$status" -eq 0 ]
  [ ! -e "$scratch_home/.hackinabox/run/mybox/gitconfig" ]
}

# --- placement, permissions, regeneration ------------------------------------

@test "generate: files land under run/<box>, never under boxes/" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SETTINGS_PATH=$scratch_home/.hackinabox/run/mybox/settings.json"* ]]
  [[ "$output" == *"MCP_PATH=$scratch_home/.hackinabox/run/mybox/mcp.json"* ]]
  # boxes/ still holds only the human-authored declaration.
  [ "$(find "$scratch_home/.hackinabox/boxes" -maxdepth 1 -type f | wc -l | tr -d ' ')" = "1" ]
}

@test "generate: the run directory is created private (0700), not world/group readable" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  perms=$(stat -f '%Lp' "$scratch_home/.hackinabox/run/mybox" 2>/dev/null || stat -c '%a' "$scratch_home/.hackinabox/run/mybox")
  [ "$perms" = "700" ]
}

@test "generate: a second call regenerates rather than appends, for a shrinking shape" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "one=http://host.docker.internal:1111/mcp" "two=http://host.docker.internal:2222/mcp" )
'
  generate "mybox"
  [ "$status" -eq 0 ]

  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "one=http://host.docker.internal:1111/mcp" )
'
  generate "mybox"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers | keys | sort | join(",")' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$output" = "one" ]
}

@test "generate: two boxes get two independent config directories" {
  write_shape "boxa" 'project="$HOME/proj"
host_mcp=( "a=http://host.docker.internal:1/mcp" )'
  write_shape "boxb" 'project="$HOME/proj"'
  generate "boxa"
  [ "$status" -eq 0 ]
  generate "boxb"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers | keys | length' "$scratch_home/.hackinabox/run/boxa/mcp.json"
  [ "$output" = "1" ]
  run jq -r '.mcpServers | keys | length' "$scratch_home/.hackinabox/run/boxb/mcp.json"
  [ "$output" = "0" ]
}

@test "generate: an invalid box name is rejected, no files written" {
  run env HOME="$scratch_home" bash -c "set -euo pipefail; $generate_script" _ "$repo_root" "-rf"
  [ "$status" -ne 0 ]
  [ ! -e "$scratch_home/.hackinabox/run" ]
}

@test "generate: a box with no shape file dies with the same message hib_shape_resolve gives" {
  run env HOME="$scratch_home" bash -c "set -euo pipefail; $generate_script" _ "$repo_root" "noshapefile"
  [ "$status" -ne 0 ]
  [[ "$output" == *"no such box 'noshapefile'"* ]]
}

# --- missing jq: must fail loudly, not silently corrupt mcp.json ------------
#
# Regression for the reviewer's blocker: bash does not propagate a failing
# command's exit status out of a command-substitution subshell under set -e
# unless that subshell's OWN LAST command also fails, and `inherit_errexit`
# is not set anywhere in this codebase. hib_config_mcp_json's internal
# `json=$(jq ...)` used to be exactly this shape — jq failing left `json`
# empty, but the function's own last command (`printf '%s' "$json"`) still
# "succeeded", so the whole call chain reported exit 0 with mcp.json
# silently overwritten by something close to empty. Reproduced directly
# against the pre-fix code (jq's `|| die` guards removed) before writing
# these: printed two "jq: command not found" lines, returned exit 0, and
# overwrote a pre-existing mcp.json with corrupted content.

@test "generate: a missing jq fails loudly (non-zero exit), not silently" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
'
  generate_without_jq "mybox"
  [ "$status" -ne 0 ]
  [[ "$output" == *"jq failed"* ]]
}

@test "generate: a missing jq does not corrupt a pre-existing mcp.json" {
  write_shape "mybox" '
project="$HOME/proj"
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
'
  # A prior successful run's output, standing in for "the box already has
  # a good mcp.json" -- the exact file the reported bug silently destroyed.
  mkdir -p "$scratch_home/.hackinabox/run/mybox"
  printf '{"mcpServers":{"pre-existing":{"type":"http","url":"http://old"}}}\n' \
    >"$scratch_home/.hackinabox/run/mybox/mcp.json"

  generate_without_jq "mybox"
  [ "$status" -ne 0 ]

  run jq -r '.mcpServers."pre-existing".url' "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$status" -eq 0 ]
  [ "$output" = "http://old" ]
}

# --- hib_config_write atomicity ----------------------------------------------

@test "hib_config_write leaves no .tmp.* file behind on success" {
  write_shape "mybox" 'project="$HOME/proj"'
  generate "mybox"
  [ "$status" -eq 0 ]
  run bash -c "shopt -s nullglob dotglob; files=(\"$scratch_home/.hackinabox/run/mybox\"/.tmp.*); echo \${#files[@]}"
  [ "$output" = "0" ]
}

@test "hib_config_write leaves dest's original content untouched when the final rename fails" {
  # The previous test only proves the ABSENCE of a stray temp file, which
  # is trivially true of a non-atomic direct write too (one is never
  # created). This one actually pins atomicity: pre-populate dest, force
  # the rename step itself to fail (a fake `mv` ahead of the real one on
  # PATH), and confirm dest still holds its ORIGINAL content rather than
  # being corrupted, truncated, or replaced.
  local target_dir="$scratch_home/.hackinabox/run/mybox"
  local dest="$target_dir/settings.json"
  mkdir -p "$target_dir"
  printf 'ORIGINAL\n' >"$dest"

  local fakebin="$BATS_TEST_TMPDIR/fake-mv-bin"
  mkdir -p "$fakebin"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakebin/mv"
  chmod +x "$fakebin/mv"

  run env HOME="$scratch_home" PATH="$fakebin:$PATH" bash -c "set -euo pipefail; $load_libs
    hib_config_write \"\$2\" 'NEW-CONTENT'" _ "$repo_root" "$dest"

  [ "$status" -ne 0 ]
  run cat "$dest"
  [ "$output" = "ORIGINAL" ]
}

@test "hib_config_write never touches another .tmp.* file in the same directory (no sweep)" {
  # Regression: a stale-.tmp.* sweep added to close a cosmetic hygiene gap
  # (accumulating leftovers from a crashed run) turned out to be able to
  # delete a CONCURRENT, still-in-flight call's own temp file -- two
  # terminals attached to the same long-lived box (an explicitly supported
  # pattern) both triggering a start-time regeneration close together would
  # race exactly like this, turning a clean rename into a raw, unnamed `mv`
  # failure. The sweep was removed rather than repaired; pin its absence
  # directly, standing in for "a concurrent call's temp file" with a
  # pre-planted one.
  write_shape "mybox" 'project="$HOME/proj"'
  local dir="$scratch_home/.hackinabox/run/mybox"
  mkdir -p "$dir"
  printf 'IN-FLIGHT-FROM-ANOTHER-CALL\n' >"$dir/.tmp.simulated-concurrent"

  generate "mybox"
  [ "$status" -eq 0 ]

  run cat "$dir/.tmp.simulated-concurrent"
  [ "$status" -eq 0 ]
  [ "$output" = "IN-FLIGHT-FROM-ANOTHER-CALL" ]
}
