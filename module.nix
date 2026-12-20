{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.splitsecure;
in
{
  options.services.splitsecure = {
    enable = lib.mkEnableOption "the SplitSecure CLI, s2, with its machine daemon and a daemon for each user";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalMD "the splitsecure-headless package of this flake, built with your nixpkgs";
      description = "The splitsecure-headless package that provides s2 and its systemd units.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    systemd.packages = [ cfg.package ];
    # NixOS ignores the [Install] section of a packaged unit, so the module
    # enables the units the way systemctl enable and systemctl --global
    # enable do.
    systemd.services.splitsecure-machine.wantedBy = [ "multi-user.target" ];
    systemd.user.services.splitsecure.wantedBy = [ "default.target" ];
  };
}
