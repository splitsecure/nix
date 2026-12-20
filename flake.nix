{
  description = "The SplitSecure CLI (s2) for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      # The package is unfree. The flake's own outputs allow it alone.
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg: lib.getName pkg == "splitsecure-headless";
          overlays = [ self.overlays.default ];
        };
    in
    {
      overlays.default = final: _prev: {
        splitsecure-headless = final.callPackage ./package.nix { };
      };

      packages = lib.genAttrs systems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          inherit (pkgs) splitsecure-headless;
          default = pkgs.splitsecure-headless;
        }
      );

      nixosModules.splitsecure = ./module.nix;
      nixosModules.default = self.nixosModules.splitsecure;

      checks.x86_64-linux.nixos-module = import ./test.nix {
        pkgs = pkgsFor "x86_64-linux";
        module = self.nixosModules.default;
      };
    };
}
