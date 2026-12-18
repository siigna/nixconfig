self: super: {
  adi1090x-plymouth = super.callPackage ./adi1090x-plymouth { };
  obdium = super.callPackage ./obdium { };
  ar-compositor = super.callPackage ./ar-compositor { };
  breezy-desktop = super.callPackage ./breezy { };
  xreal-one-ctl = super.callPackage ./xreal-one-ctl { };
  fargo-dtc4250e-driver = super.callPackage ./fargo-dtc4250e-driver { };
  goccc = super.callPackage ./goccc { };
  dippy = super.callPackage ./dippy { };
  agnix = super.callPackage ./agnix { };
  empryo = super.callPackage ./empryo { };
  jlcone = super.callPackage ./jlcone { };
  escargot-tool = super.callPackage ./escargot-tool { };
  escargot-tool-wine = self.callPackage ./escargot-tool/wine.nix { };
  claude-plugins = self.callPackage ./claude-plugins { };
  reversepuck = super.callPackage ./reversepuck { };
  # Downgrade alsa-ucm-conf to 1.2.8
  # https://github.com/Jovian-Experiments/Jovian-NixOS/issues/88
  #alsa-ucm-conf = super.callPackage ./alsa-ucm-conf { };
}
