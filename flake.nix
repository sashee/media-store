{
  description = "media-store: a web-based media library with end-to-end encryption, on e2ee-store";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    # The backend, the SDK and the NixOS module's building blocks. It follows nixpkgs, so its packages and its checks
    # (which run here too) are built with this flake's nixpkgs, and so with a host's that this flake follows.
    e2ee-store = {
      url = "github:sashee/e2ee-store";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The iroh tunnel tools (iroh-pipe-listen-unix etc.), for `make iroh` only: the development loop's way to the
    # Android app. Neither the module nor the checks use it.
    iroh-pipe = {
      url = "github:sashee/iroh-pipe";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      e2ee-store,
      iroh-pipe,
    }:
    let
      inherit (nixpkgs) lib;
      packagesFor =
        pkgs:
        let
          system = pkgs.stdenv.hostPlatform.system;
          e2ee = e2ee-store.packages.${system};
        in
        {
          # e2ee-store's, at the version flake.lock pins: `make deps` links them into data/.
          inherit (e2ee) backend sdk;
          # `make iroh` links it into data/.
          inherit (iroh-pipe.packages.${system}) iroh-pipe;
          web = pkgs.callPackage ./web/package.nix { inherit (e2ee) sdk; };
        };
      # e2ee-store's systems, the ones CI runs every check on: its checks are part of this flake's.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # `imports = [ media-store.nixosModules.default ];`. It builds the packages with the module's `pkgs`, so with
      # a host's own nixpkgs, overlays and config.
      nixosModules.default = lib.modules.importApply ./nix/module.nix { inherit e2ee-store; };

      packages = forAllSystems packagesFor;

      # media-store's checks and e2ee-store's (as e2ee-store-*), all built with the given package set. For a
      # host that deploys the module with a nixpkgs this flake does not follow -- one machine's own pin --
      # and so has to test it with that nixpkgs too: `checks` below pins them to this flake's lock.
      #
      # e2ee-store's part is rebuilt from its files rather than taken from its `packages` and `checks`,
      # which are built with its own nixpkgs input. They are the same files the module builds the backend
      # and SDK from (e2ee-store's nix/lib.nix), so with the same package set these are the derivations a
      # host deploys.
      lib.checksFor =
        pkgs:
        let
          e2ee = {
            backend = pkgs.callPackage "${e2ee-store}/backend/package.nix" { };
            sdk = pkgs.callPackage "${e2ee-store}/sdk/package.nix" { };
          };
        in
        import ./nix/checks.nix {
          inherit pkgs;
          inherit (e2ee) backend sdk;
          web = pkgs.callPackage ./web/package.nix { inherit (e2ee) sdk; };
          inherit (e2ee-store.lib) instanceTest;
          module = self.nixosModules.default;
        }
        // lib.mapAttrs' (name: lib.nameValuePair "e2ee-store-${name}") (
          e2ee
          // import "${e2ee-store}/nix/checks.nix" {
            inherit pkgs;
            inherit (e2ee) backend;
          }
        );

      # checksFor with this flake's nixpkgs.
      checks = forAllSystems self.lib.checksFor;

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            # local serving: socat forwards a loopback port to the backend's socket
            pkgs.socat
            # frontend unit tests
            pkgs.nodejs
            # end-to-end tests: Playwright drives Nix's Chromium
            (pkgs.python3.withPackages (p: [ p.playwright ]))
            pkgs.chromium
            pkgs.gnumake
          ];
          # Chromium looks for fonts even headless; without a config it warns on every start.
          FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
        };
      });
    };
}
