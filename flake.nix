# ==================================================================================================
# kiln Development Flake
# ==================================================================================================

{
  description = "kiln packages and development environment";

  nixConfig = {
    extra-substituters = [ "https://cache.hakula.xyz" ];
    extra-trusted-public-keys = [ "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0=" ];
  };

  # ------------------------------------------------------------------------------------------------
  # Inputs
  # ------------------------------------------------------------------------------------------------
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    devkit = {
      url = "github:hakulab/devkit/v9";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    kiln-tailwindcss = {
      url = "github:hakulab/kiln-tailwindcss/v0.1.7";
      inputs = {
        devkit.follows = "devkit";
        nixpkgs.follows = "nixpkgs";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Outputs
  # ------------------------------------------------------------------------------------------------
  outputs =
    {
      nixpkgs,
      rust-overlay,
      devkit,
      kiln-tailwindcss,
      ...
    }:
    devkit.lib.eachSystem devkit.lib.systems (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        rustVersion = (pkgs.lib.importTOML ./Cargo.toml).workspace.package.rust-version;
        rustBin = rust-overlay.lib.mkRustBin { } pkgs;
        rustToolchain = rustBin.fromRustupToolchainFile ./rust-toolchain.toml;

        cssCompiler = kiln-tailwindcss.packages.${system}.default;

        kiln = pkgs.callPackage ./package.nix {
          inherit cssCompiler;
        };

        # ------------------------------------------------------------------------------------------
        # Pre-commit Hooks
        # ------------------------------------------------------------------------------------------
        dk = devkit.lib.mkLib pkgs;
        preCommit = dk.preCommit {
          src = ./.;
          hooks = {
            # Rust
            clippy = {
              enable = true;
              packageOverrides = {
                cargo = rustToolchain;
                clippy = rustToolchain;
              };
              settings.extraArgs = "--locked --all-targets --all-features";
            };
            rust-conventions.enable = true;
            rustfmt = {
              enable = true;
              packageOverrides = {
                cargo = rustToolchain;
                rustfmt = rustToolchain;
              };
            };

            # Config
            markdownlint-cli2.settings.configPath = ".markdownlint-cli2.jsonc";
            prettier.enable = true;
            taplo.enable = true;

            # Shell
            shellcheck.enable = true;
            shfmt.enable = true;
          };
        };

      in
      {
        # ------------------------------------------------------------------------------------------
        # Dev Shells
        # ------------------------------------------------------------------------------------------
        devShells = {
          default = pkgs.mkShell {
            name = "kiln-dev";

            packages = [
              rustToolchain
              cssCompiler
              dk.nodeToolchain.nodejs
            ]
            ++ (with pkgs; [
              cargo-llvm-cov
              dav1d
              git-cliff
              pagefind
              pkg-config
            ])
            ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isDarwin pkgs.libiconv;

            inputsFrom = [ preCommit ];

            env.RUST_BACKTRACE = "1";
          };

          msrv = pkgs.mkShell {
            name = "kiln-msrv";

            packages = [
              rustBin.stable.${pkgs.lib.versions.pad 3 rustVersion}.minimal
            ]
            ++ (with pkgs; [
              dav1d
              pkg-config
            ]);
          };
        };

        # ------------------------------------------------------------------------------------------
        # Packages
        # ------------------------------------------------------------------------------------------
        packages = {
          default = kiln;
          inherit kiln;
        };

        # ------------------------------------------------------------------------------------------
        # Checks
        # ------------------------------------------------------------------------------------------
        checks.package = kiln;

        # ------------------------------------------------------------------------------------------
        # Formatter
        # ------------------------------------------------------------------------------------------
        formatter = pkgs.nixfmt-tree;
      }
    );
}
