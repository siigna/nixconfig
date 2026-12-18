# JLCONE — JLCPCB's desktop app (Electron), as the upstream AppImage.
# To bump: change `version`, then `nix store prefetch-file` the new URL for the hash.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "jlcone";
  version = "1.0.74";

  src = fetchurl {
    url = "https://rs.jlcone.com/static/APP/app_version/jlcone-${version}.AppImage";
    hash = "sha256-Bs9nnJgwg2Cqop/PTS2KuX+bZm1jx0xvK0jkHbo65j4=";
  };

  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${contents}/jlcone.desktop $out/share/applications/jlcone.desktop
    substituteInPlace $out/share/applications/jlcone.desktop \
      --replace-fail 'Exec=AppRun --no-sandbox' 'Exec=jlcone'
    install -Dm444 ${contents}/usr/share/icons/hicolor/256x256/apps/jlcone.png \
      $out/share/icons/hicolor/256x256/apps/jlcone.png
  '';

  meta = {
    description = "JLCPCB desktop app for PCB/3D-printing/CNC ordering (prebuilt AppImage)";
    homepage = "https://jlcpcb.com/";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "jlcone";
  };
}
