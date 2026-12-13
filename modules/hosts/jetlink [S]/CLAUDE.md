# jetlink (Jetson, system-manager)

Jetson Orin Nano Super running Ubuntu (Jetson Linux R39.2.1 / JetPack 7.2.1) with jetlink installed by
its own installer (not Nix). Nix 2.36 multi-user + flakes; `jetson` is a trusted user. Reached as
`jetson@jetlink` over Tailscale, or `192.168.55.1` over its USB-C cable.

- `[S]` = system-manager host (not NixOS). `flake-parts.nix` builds `flake.systemConfigs.jetlink`;
  `_system.nix` is the system-manager module (the `_` keeps import-tree from loading it).
- Deploy: `make jetlink-switch` — evaluates here, builds on the Jetson's store (`--store ssh-ng://`,
  aarch64; the Deck can't build it), then `register-profile` + `activate` with sudo on the Jetson.
- `services.userborn.enable = false`: Ubuntu owns users. Activation still logs
  "userborn.service not found"; harmless.
- `nix.enable` stays false (system-manager default): `/etc/nix/nix.conf` is the installer's, edited
  by hand (`experimental-features`, `trusted-users = root jetson`).
- `jetlink-status` input is github:siigna/jetlink-status; bump with `nix flake update jetlink-status`.
  The LED is the case power-button LED on pin 29 (`--single`); drop the flag for a red/green LED
  on pins 29 (green) + 31 (red).
- Secrets stay out of the store: `/etc/jetlink-led.conf` (jetlink web password, root 0600); the unit
  has `ConditionPathExists` on it.
