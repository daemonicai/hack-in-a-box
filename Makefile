# dmons-scaffold: 0.5.0
# hack-in-a-box — gate targets.
#
# Every gate prints its own exit code as `LABEL_EXIT:<n>` and exits with it, so a
# report can quote the code rather than an agent's reading of the output. This is
# not cosmetic: a tool can exit non-zero while printing output that reads exactly
# like a clean run. `shfmt -d` is exactly that case here — it prints a plain diff,
# with no error text at all, and exits 1.
#
# `gates` runs every gate in its set WITHOUT stopping at the first failure, so one
# invocation reports the whole picture instead of hiding the rest behind gate one.
#
# The active OpenSpec changes are discovered, not hardcoded, so the command string
# stays stable as changes come and go.
#
# SHELL_FILES is discovered the same way: every *.sh in the tree, plus the entry
# script, MINUS docs/. Discovery is deliberate — an earlier version listed
# `hackinabox` and `lib/*.sh` explicitly, which silently scoped the gates to the
# two files that happened to exist at the time. A broken script dropped into
# image/ passed all five gates while `bash -n` and `shellcheck` failed it
# directly. Anything shell-shaped is gated the moment it appears; nothing has to
# remember to widen this line.
#
# Three exclusions, each holding material this project does not own, and
# excluding them is what lets discovery be broad everywhere else:
#   docs/                      — preserved spike material.
#                                docs/spike/bootstrap-prototype.sh does not
#                                satisfy `shfmt -i 2 -ci`.
#   openspec/changes/archive/  — shipped changes. CHANGES excludes it for the
#                                same reason; the two must agree, or an example
#                                script in an archived proposal would redden the
#                                gates over immutable history.
#   .claude/                   — vendored by `dmons:update-scaffold`, which says
#                                in terms: "Do not edit either script … anything
#                                you adapt is a hole." dmons-guard.sh trips
#                                SC2221/SC2222 on a redundant glob. Editing it to
#                                please our linter would fork a file the next
#                                migration overwrites, so the exclusion is the
#                                honest move — not a workaround.
#
# DISCOVERY IS BY EXTENSION, so the convention is load-bearing: shell files are
# named *.sh, tests *.bats. An extensionless `image/bootstrap` is rejected by
# bash -n, shellcheck AND shfmt when run against it directly, yet is invisible
# here and the gates stay green. Anything shell-shaped must carry .sh to be
# gated — that is the rule, and it is written here because it cannot be
# inferred from the code.
#
# *.bats files are NOT in SHELL_FILES — `@test` is not valid Bash, so bash -n and
# shellcheck would reject the suite. The test gate covers those.
#
# The guards below keep bash/shfmt/shellcheck from ever being invoked with zero
# arguments, which would make them read stdin instead of failing.

SHELL := /bin/bash

CHANGES := $(notdir $(patsubst %/,%,$(filter-out %/archive/,$(wildcard openspec/changes/*/))))

# $(strip) for the same reason it is load-bearing below: `validate` guards on
# `[ -z "$(SPECS)" ]`, and a lone space would make that guard silently false.
SPECS := $(strip $(wildcard openspec/specs/*/spec.md))

# $(strip) is load-bearing: two empty results still leave the literal space
# between them, and `[ -z " " ]` is false — the guards below would never fire and
# the gates would silently read stdin instead.
SHELL_FILES := $(strip $(wildcard hackinabox) \
  $(shell find . -name '*.sh' \
    -not -path './docs/*' \
    -not -path './.git/*' \
    -not -path './.claude/*' \
    -not -path './openspec/changes/archive/*' | sed 's|^\./||' | sort))

BATS_FILES := $(strip $(shell find test -name '*.bats' 2>/dev/null | sort))

.PHONY: build test format lint validate changes gates image shell-files

# --- bash ----------------------------------------------------------------------

# The loop is not stylistic. `bash -n a.sh b.sh` syntax-checks ONLY a.sh — the
# remaining arguments become the script's positional parameters ($1, $2), so a
# syntax error in any file but the first exits 0. That is not hypothetical: this
# gate read BUILD_EXIT:0 for the whole of section 1 while never once checking
# lib/log.sh. shellcheck and shfmt do accept file lists; bash -n does not.
build:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found"; code=1; \
	else \
		code=0; \
		for f in $(SHELL_FILES); do bash -n "$$f" || code=$$?; done; \
	fi; \
	echo "BUILD_EXIT:$$code"; exit $$code

# -r is load-bearing, and so is discovering BATS_FILES recursively: plain
# `bats test/` skips subdirectories entirely, so test/shape/x.bats would never
# run while TEST_EXIT:0 claimed it had. Harmless with one flat suite; a lie the
# moment the suite is organised per capability.
#
# The bash-version guard is about TEST FIDELITY, not about the launcher. Two
# different runtimes are in play and it is easy to conflate them:
#
#   hackinabox, lib/*.sh   run on the HOST      — macOS: /bin/bash is 3.2.57,
#                                                 Homebrew bash is 5.x
#   image/*.sh             run in the CONTAINER — Debian bookworm, bash 5.2
#
# The suite runs image/*.sh on the HOST against a scratch $HOME. Those scripts
# are written for the container's bash 5.2, so if the host's `env bash` ever
# resolved to 3.2 the bootstrap suite would be exercising a shell production
# never uses — passing or failing for reasons that do not exist in a real box.
# `#!/usr/bin/env bash` makes that depend on PATH ordering, which is not a
# property anyone is testing. A check inside hackinabox cannot cover this,
# because `make test` invokes bats directly and never goes through the launcher.
BASH_MAJOR := $(shell env bash -c 'echo $${BASH_VERSINFO[0]}' 2>/dev/null)

test:
	@if [ -z "$(BATS_FILES)" ]; then \
		echo "no bats tests found under test/"; code=1; \
	elif [ -z "$(BASH_MAJOR)" ] || [ "$(BASH_MAJOR)" -lt 4 ]; then \
		echo "bash 4+ required to run the suite faithfully; 'env bash' is $(BASH_MAJOR)."; \
		echo "image/*.sh target the container's bash 5.2 — testing them under"; \
		echo "macOS's bash 3.2 measures a shell production never uses."; \
		echo "  brew install bash   (and ensure it precedes /bin on PATH)"; \
		code=1; \
	else \
		bats -r test/; code=$$?; \
	fi; \
	echo "TEST_EXIT:$$code"; exit $$code

format:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found"; code=1; \
	else \
		shfmt -d -i 2 -ci $(SHELL_FILES); code=$$?; \
	fi; \
	echo "FORMAT_EXIT:$$code"; exit $$code

lint:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found"; code=1; \
	else \
		shellcheck -x $(SHELL_FILES); code=$$?; \
	fi; \
	echo "LINT_EXIT:$$code"; exit $$code

# --- spec ----------------------------------------------------------------------

# Validates the main specs, plus every active change (archive excluded).
#
# The original rule made "no active change" a hard failure, on the correct
# reasoning that an empty run must never report VALIDATE_EXIT:0 while having
# validated nothing. Archiving the first change exposed the hole in it: with
# everything shipped and nothing in flight — a legitimate state, and the state
# this repo is in between changes — the gate went red with no defect present.
#
# The intent is kept rather than weakened. Specs are validated on every run, so
# there is always something under test; changes are validated when any exist;
# and if the repo has neither, that IS a vacuous run and still fails.
validate:
	@fail=0; \
	if [ -z "$(SPECS)" ] && [ -z "$(CHANGES)" ]; then \
		echo "nothing to validate: no specs under openspec/specs/ and no active change"; fail=1; \
	else \
		if [ -n "$(SPECS)" ]; then openspec validate --specs --strict || fail=1; fi; \
		if [ -n "$(CHANGES)" ]; then \
			for c in $(CHANGES); do openspec validate $$c --strict || fail=1; done; \
		else \
			echo "no active change in flight; validated main specs only"; \
		fi; \
	fi; \
	echo "VALIDATE_EXIT:$$fail"; exit $$fail

changes:
	@echo "$(CHANGES)"

# Exposes the gates' own scope so it can be asserted on. The scoping bug this
# target exists to prevent was invisible precisely because nothing could see what
# the gates were covering — a green run and a green run over almost nothing are
# indistinguishable from the outside. test/gate-scope.bats reads this.
shell-files:
	@printf '%s\n' $(SHELL_FILES)

# --- gate sets -----------------------------------------------------------------

gates:
	@$(MAKE) --no-print-directory -k build test format lint validate; code=$$?; \
	echo "GATES_EXIT:$$code"; exit $$code

# --- housekeeping --------------------------------------------------------------

# Not a gate: it needs a live Docker daemon, so it can never sit in a gate set, and
# building the base image is not something a worker does as part of a block.
image:
	@docker build -t hackinabox-base:latest image/; code=$$?; \
	echo "IMAGE_EXIT:$$code"; exit $$code
