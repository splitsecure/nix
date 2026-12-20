# The SplitSecure CLI for NixOS

This flake installs the SplitSecure CLI on NixOS. Its command is `s2`.

Each SplitSecure release rewrites this repository. `sources.json` names the release, and pins its tarball for each system by URL and hash. The flake supports `x86_64-linux` and `aarch64-linux`.

## Install

Add the flake to the inputs of your system's flake, import its module, and enable it:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    splitsecure = {
      url = "github:splitsecure/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, splitsecure, ... }:
    {
      nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
        modules = [
          ./configuration.nix
          splitsecure.nixosModules.default
          {
            services.splitsecure.enable = true;
            nixpkgs.config.allowUnfreePredicate =
              pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "splitsecure-headless" ];
          }
        ];
      };
    };
}
```

Then rebuild the system:

```sh
sudo nixos-rebuild switch --flake .#my-host
```

The SplitSecure CLI is proprietary, so nixpkgs builds it only once you allow it. The `allowUnfreePredicate` line above allows this package alone. If your configuration sets `nixpkgs.config.allowUnfree = true`, leave the line out. If it already sets `allowUnfreePredicate`, add `"splitsecure-headless"` to the names that your predicate allows.

## What the module does

`services.splitsecure.enable = true` does what the Debian and Fedora packages do on other distributions:

- It puts `s2` on every user's `PATH`.
- It starts the machine daemon, `splitsecure-machine.service`, at boot.
- It enables the user service `splitsecure.service` for all users. At login, the service starts the user's daemon if the user ran `s2` before. For a new user, the first `s2` command starts it.

Each unit is the release's own, with the path of `s2` in the Nix store.

`services.splitsecure.package` sets the package to use. By default, the module builds this flake's package with your nixpkgs.

## Update

Update the `splitsecure` input, then rebuild:

```sh
nix flake update splitsecure
sudo nixos-rebuild switch --flake .#my-host
```

The rebuild restarts the machine daemon. After an update to a newer release, each user's daemon restarts at that user's next `s2` command.

## Other outputs

- `packages.<system>.default`, also named `splitsecure-headless`: the package alone, with `s2` and the two systemd units.
- `overlays.default`: adds `pkgs.splitsecure-headless`.
- `checks.x86_64-linux.nixos-module`: a NixOS VM test that enables the module and starts both daemons.
