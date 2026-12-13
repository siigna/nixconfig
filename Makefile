FLAKE ?= 1
NOBUILDERS ?= 0
HOST ?= nixdeck
# Deploy over SSH instead of locally, e.g. make switch HOST=steammachine TARGET=root@steammachine
TARGET ?=

ifeq ($(FLAKE),1)
FLAKE_ARG = --flake .\#$(HOST)
else
FLAKE_ARG =
endif

ifneq ($(TARGET),)
TARGET_ARG = --target-host $(TARGET)
else
TARGET_ARG =
endif

# Evaluate here, but realise (substitute + build) on the Steam Machine and copy only the finished
# closure back, so nixdeck doesn't fetch/unpack thousands of paths itself. BUILDHOST= to do it all
# locally (e.g. steammachine is off).
BUILDHOST ?= nix-ssh@steammachine

ifneq ($(BUILDHOST),)
BUILDHOST_ARG = --build-host $(BUILDHOST)
else
BUILDHOST_ARG =
endif

ifeq ($(NOBUILDERS),1)
BUILDERS_ARG = --builders ''
else
BUILDERS_ARG =
endif

# With --build-host the out-link lands on the build host, so link ./result here from the printed path.
build:
	@out=$$(nixos-rebuild build $(FLAKE_ARG) $(BUILDERS_ARG) $(BUILDHOST_ARG)) && \
	  nix-store --realise "$$out" --add-root result --indirect >/dev/null && echo "$$out"

switch:
	sudo nixos-rebuild switch $(FLAKE_ARG) $(BUILDERS_ARG) $(BUILDHOST_ARG) $(TARGET_ARG)

boot:
	sudo nixos-rebuild boot $(FLAKE_ARG) $(BUILDERS_ARG) $(BUILDHOST_ARG) $(TARGET_ARG)

# jetlink (Jetson, Ubuntu + system-manager): evaluate here, build on the Jetson's own store (aarch64),
# then register the profile and activate it there.
JETLINK ?= jetson@jetlink

jetlink-switch:
	@drv=$$(nix eval --raw .\#systemConfigs.jetlink.drvPath) && \
	  nix copy --derivation --to ssh-ng://$(JETLINK) "$$drv" && \
	  out=$$(nix build --no-link --print-out-paths --store ssh-ng://$(JETLINK) "$$drv^*") && \
	  echo "$$out" && \
	  ssh -t $(JETLINK) "sudo $$out/bin/register-profile && sudo $$out/bin/activate"

update:
	nix flake update

update-claude:
	nix flake update claude-code-nix

# Option dependency tracking (requires patched nix — provided via devShell)
# Run track-build first to populate ./result, then use the diff/show targets.

track-build:
	nix develop .#tracking --command nixos-rebuild build --flake .#nixdeck-tracked

# Browse from flake reference directly (no prior track-build needed)
track-show:
	nix develop .#tracking --command nixos-config show .#nixdeck-tracked

# Browse ./result from a prior track-build
track-show-result:
	nix develop .#tracking --command nixos-config show ./result

# Diff current system vs ./result (all values)
track-diff:
	nix develop .#tracking --command nixos-config diff /run/current-system ./result

# Diff showing only explicitly defined values
track-diff-explicit:
	nix develop .#tracking --command nixos-config diff --explicit /run/current-system ./result

# Textual pseudo-nix diff of explicitly defined values
track-text-diff:
	nix develop .#tracking --command nixos-config text-diff --explicit /run/current-system ./result

.PHONY: build switch boot update update-claude \
        track-build track-show track-show-result \
        track-diff track-diff-explicit track-text-diff
