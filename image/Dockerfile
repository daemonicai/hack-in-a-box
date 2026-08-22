# hackinabox-base — the base image every project's own Dockerfile builds
# FROM. Debian slim, a non-root user with passwordless sudo (ADR-0006; also
# what lets --dangerously-skip-permissions run at all, since Claude Code
# refuses it as root), Claude Code installed into $HOME so its self-update
# survives a rebuild, and the $HOME bootstrap that ADR-0005 requires.
#
# Stays minimal on purpose (box-image spec): toolchain OS dependencies belong
# in a project's own Dockerfile, or are installed in-session with sudo.
FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git openssh-client less procps locales sudo \
    && sed -i 's/^# *\(en_GB.UTF-8\)/\1/' /etc/locale.gen && locale-gen \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=en_GB.UTF-8 LC_ALL=en_GB.UTF-8

RUN useradd -m -u 1000 -s /bin/bash hib \
    && echo 'hib ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/hib \
    && chmod 0440 /etc/sudoers.d/hib

# bootstrap.sh is a tool, not state (ADR-0005 rule 1) — it is what a rebuild
# must be able to change. COPY'd root-owned to /usr/local *before* the USER
# switch below, never into $HOME: $HOME is the volume, seeded from the image
# only on first creation, so a copy shipped inside it would freeze at
# whatever version a box happened to be created with and no image fix could
# ever reach an existing box again. entrypoint.sh runs it again on every
# container start (block 3.1), which is what lets a rebuilt image's bootstrap
# reach a box that already exists.
COPY --chmod=0755 bootstrap.sh /usr/local/lib/hackinabox/bootstrap.sh
COPY --chmod=0755 entrypoint.sh /usr/local/lib/hackinabox/entrypoint.sh

USER hib
WORKDIR /home/hib

# CLAUDE_CONFIG_DIR moves .claude.json's second copy alongside ~/.claude, per
# ADR-0005. BASH_ENV targets .bashrc itself, not env.sh — bootstrap.sh is
# what restructures .bashrc so that's safe to source non-interactively.
ENV PATH=/home/hib/.local/bin:$PATH \
    CLAUDE_CONFIG_DIR=/home/hib/.claude \
    BASH_ENV=/home/hib/.bashrc

# Pipefail from here down: `curl | bash` masks a failed download as a
# successful layer under the default `/bin/sh -c` shell form, and there is no
# Dockerfile linter to catch it.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Verified order: installer first, then the bootstrap that seeds .claude.json
# and restructures .bashrc. Running the installer during the build otherwise
# leaves a ~/.claude/backups/ entry with no .claude.json beside it, which
# prints a three-line warning on every start until bootstrap.sh seeds {}.
RUN curl -fsSL https://claude.ai/install.sh | bash

# Run as hib so it seeds hib's $HOME. The script itself lives outside $HOME
# (above); this just applies it to the volume the first time it exists, so a
# freshly created box is already correct even before its first `docker
# start`. entrypoint.sh below re-runs the same script on every start after
# that — this build-time run is belt and suspenders, not the only run.
RUN /usr/local/lib/hackinabox/bootstrap.sh

# ENTRYPOINT, not a launcher-side step: `docker run`/`docker start` invoke it
# on every container start with no dependency on any host-side code, which is
# the literal event box-state's bootstrap requirement is written against. It
# execs into CMD as its last act (never lingers as a supervising process),
# so `docker exec` for a session — which does not re-run ENTRYPOINT — is
# unaffected either way.
ENTRYPOINT ["/usr/local/lib/hackinabox/entrypoint.sh"]
CMD ["sleep", "infinity"]
