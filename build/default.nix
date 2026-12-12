let

  # Packages
  pkgs = import <nixpkgs> {};

  # Legacy Garmin Dependencies
  legacy = import (builtins.fetchTarball "https://channels.nixos.org/nixos-25.05/nixexprs.tar.xz") {
    system = builtins.currentSystem;

    config.allowInsecurePredicate = pkg:
      builtins.elem (pkgs.lib.getName pkg) [
        "webkitgtk"
        "libsoup"
      ];
  };

  # SDK Manager
  SDKManager = pkgs.buildGoModule rec {

    pname = "connect-iq-sdk-manager-cli";
    version = "0.8.4";

    src = pkgs.fetchFromGitHub {
      owner = "lindell";
      repo = pname;
      rev = "v${version}";
      hash = "sha256-NEzy+lvBAvrapR6lq7k8b/3N4Os3Q7Wx4Vfv5qcjJiU=";
    };

    doCheck = false;
    proxyVendor = true;
    vendorHash = "sha256-mr/i4lTLUn8VBHHdyNntPQBgAfcMLlFjL6qhh2r2a7k=";

  };

  # FontBM
  fontbm = pkgs.stdenv.mkDerivation rec {

    pname = "fontbm";
    version = "0.7.1";

    src = pkgs.fetchFromGitHub {
      owner = "vladimirgamalyan";
      repo = pname;
      rev = "v${version}";
      hash = "sha256-gGB0/CwI8WyZFQH3isrbMblnYRynJMHuWAhyv33K7qI=";
    };

    nativeBuildInputs = [
      pkgs.cmake
      pkgs.pkg-config
    ];

    buildInputs = [
      pkgs.freetype
    ];

    cmakeFlags = [
      "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    ];

    buildPhase = ''
      runHook preBuild
      cmake --build . --target fontbm --parallel "$NIX_BUILD_CORES"
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 fontbm "$out/bin/fontbm"
      runHook postInstall
    '';

  };

  # Custom Font
  myfonts = import "${builtins.fetchGit {
    url = "https://github.com/luis-caldas/myfonts.git";
    ref = "refs/heads/master";
  }}/default.nix" {
    inherit pkgs;

  };

  # Garmin Bitmap Fonts
  watchfaceFonts = pkgs.runCommand "garmin-watchface-fonts" {

    nativeBuildInputs = [
      fontbm
    ];

  } ''
    mkdir -p "$out"

    bash ${../fonts.sh} \
      "${myfonts}/share/fonts/truetype/CourierPrime-Bold.ttf" \
      "$out"
  '';

  # Garmin FHS Environment
  garmin = pkgs.buildFHSEnv {

    name = "garmin-run";

    targetPkgs = p: with p; [

      # Java
      openjdk

      # Legacy Dependencies
      legacy.webkitgtk_4_0
      legacy.libsoup_2_4

      # Needed
      libusb1
      zlib
      libjpeg8
      libpng

      # Networking
      glib-networking

      # Extra
      libsecret
      expat
      udev

      # Visual
      fontconfig
      freetype
      gdk-pixbuf
      pango
      cairo
      gtk3
      atk

      # Xorg
      libxxf86vm
      libxext
      libx11
      libsm
      libxkbcommon

      # Default
      glib.out
      stdenv.cc.cc.lib

    ];

    runScript = "bash";

  };

in pkgs.mkShell {

  packages = [

    # Garmin
    SDKManager
    garmin

    # Font
    fontbm

    # Utilities
    pkgs.procps

  ];

  WATCHFACE_RESOURCES = "${watchfaceFonts}";

  shellHook = ''
    export GIO_MODULE_DIR=${pkgs.glib-networking}/lib/gio/modules/
  '';

}
