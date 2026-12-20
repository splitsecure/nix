{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (stdenvNoCC.hostPlatform) system;
  source = sources.systems.${system} or (throw "splitsecure-headless has no build for ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "splitsecure-headless";
  inherit (sources) version;

  src = fetchurl { inherit (source) url hash; };

  dontConfigure = true;
  dontBuild = true;
  # The release's static binary, as SplitSecure built it.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 usr/bin/s2 $out/bin/s2
    install -Dm644 usr/lib/systemd/system/splitsecure-machine.service $out/lib/systemd/system/splitsecure-machine.service
    install -Dm644 usr/lib/systemd/user/splitsecure.service $out/lib/systemd/user/splitsecure.service
    substituteInPlace $out/lib/systemd/system/splitsecure-machine.service $out/lib/systemd/user/splitsecure.service \
      --replace-fail "ExecStart=/usr/bin/s2 " "ExecStart=$out/bin/s2 "
    runHook postInstall
  '';

  # Each unit is the release's, but for the path of s2.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    for unit in lib/systemd/system/splitsecure-machine.service lib/systemd/user/splitsecure.service; do
      sed "s|^ExecStart=$out/bin/s2 |ExecStart=/usr/bin/s2 |" $out/$unit | cmp - usr/$unit
    done
    runHook postInstallCheck
  '';

  meta = {
    description = "Command-line tool and daemon for SplitSecure vaults";
    homepage = "https://splitsecure.com/";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources.systems;
    mainProgram = "s2";
  };
}
