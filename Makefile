# dmons-scaffold: 0.4.0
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
# SHELL_FILES is discovered the same way. The gates scope themselves to it rather
# than scanning the tree, so preserved reference material under docs/ is never
# gated — and so bash/shfmt/shellcheck are never invoked with zero arguments,
# which would make them read stdin instead of failing.

SHELL := /bin/bash

CHANGES := $(notdir $(patsubst %/,%,$(filter-out %/archive/,$(wildcard openspec/changes/*/))))

# $(strip) is load-bearing: two empty $(wildcard) results still leave the literal
# space between them, and `[ -z " " ]` is false — the guards below would never fire
# and the gates would silently read stdin instead.
SHELL_FILES := $(strip $(wildcard hackinabox) $(wildcard lib/*.sh))

.PHONY: build test format lint validate changes gates image

# --- bash ----------------------------------------------------------------------

build:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found (hackinabox, lib/*.sh)"; code=1; \
	else \
		bash -n $(SHELL_FILES); code=$$?; \
	fi; \
	echo "BUILD_EXIT:$$code"; exit $$code

test:
	@if [ -z "$(wildcard test/*.bats)" ]; then \
		echo "no bats tests found under test/"; code=1; \
	else \
		bats test/; code=$$?; \
	fi; \
	echo "TEST_EXIT:$$code"; exit $$code

format:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found (hackinabox, lib/*.sh)"; code=1; \
	else \
		shfmt -d -i 2 -ci $(SHELL_FILES); code=$$?; \
	fi; \
	echo "FORMAT_EXIT:$$code"; exit $$code

lint:
	@if [ -z "$(SHELL_FILES)" ]; then \
		echo "no shell sources found (hackinabox, lib/*.sh)"; code=1; \
	else \
		shellcheck -x $(SHELL_FILES); code=$$?; \
	fi; \
	echo "LINT_EXIT:$$code"; exit $$code

# --- spec ----------------------------------------------------------------------

# Validates every active change (archive excluded). No active change is a failure,
# not a silent pass — an empty run would otherwise report VALIDATE_EXIT:0 while
# having validated nothing.
validate:
	@fail=0; \
	if [ -z "$(CHANGES)" ]; then \
		echo "no active change found under openspec/changes/"; fail=1; \
	else \
		for c in $(CHANGES); do openspec validate $$c --strict || fail=1; done; \
	fi; \
	echo "VALIDATE_EXIT:$$fail"; exit $$fail

changes:
	@echo "$(CHANGES)"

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
