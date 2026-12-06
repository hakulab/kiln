{
  lib,
  avifSupport ? true,
  cssCompiler,
  dav1d,
  git,
  makeWrapper,
  oniguruma,
  pagefind,
  pkg-config,
  rustPlatform,
  tzdata,
}:

rustPlatform.buildRustPackage {
  inherit ((lib.importTOML ./Cargo.toml).workspace.package) version;
  pname = "kiln";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./.cargo
      ./Cargo.toml
      ./Cargo.lock
      ./crates
    ];
  };
  cargoLock.lockFile = ./Cargo.lock;

  buildFeatures = lib.optional avifSupport "avif";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [ oniguruma ] ++ lib.optional avifSupport dav1d;

  env.RUSTONIG_SYSTEM_LIBONIG = "1";

  nativeCheckInputs = [
    cssCompiler
    git
    pagefind
    tzdata
  ];
  preCheck = ''
    export TZDIR=${tzdata}/share/zoneinfo
  '';

  postFixup = ''
    wrapProgram $out/bin/kiln --prefix PATH : ${
      lib.makeBinPath [
        cssCompiler
        pagefind
      ]
    }
  '';

  meta = {
    description = "Custom static site generator powering hakula.xyz";
    homepage = "https://github.com/hakulab/kiln";
    license = lib.licenses.mit;
    mainProgram = "kiln";
  };
}
