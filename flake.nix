{
  inputs = {
    nixpkgs.url = github:nixos/nixpkgs/nixpkgs-unstable;
    # Newer than nixpkgs, for Quickshell 0.3.2. Separate, because qsb in the dev shell compiles
    # shaders that older versions of Qt have to be able to load.
    nixpkgs-quickshell.url = github:nixos/nixpkgs/nixpkgs-unstable;
  };
  outputs = { self, nixpkgs, nixpkgs-quickshell }:
    let
      forAllSystems = with nixpkgs.lib; f: foldAttrs mergeAttrs { }
        (map (s: { ${s} = f s; }) systems.flakeExposed);
    in
    {
      packages = forAllSystems (system:
        let pkgs = nixpkgs-quickshell.legacyPackages.${system}; in
        {
          # The Quickshell in nixpkgs only finds the Qt modules it was built with. Wrapping it adds
          # the others without compiling it again.
          default = pkgs.symlinkJoin {
            name = "quickshell-with-modules-${pkgs.quickshell.version}";
            paths = [ pkgs.quickshell ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild =
              let
                modules = with pkgs.qt6; [ qtmultimedia qtquick3d qtimageformats ];
                path = dir: pkgs.lib.makeSearchPath dir modules;
              in
              ''
                rm $out/bin/quickshell $out/bin/qs
                makeWrapper ${pkgs.quickshell}/bin/quickshell $out/bin/quickshell \
                  --prefix NIXPKGS_QT6_QML_IMPORT_PATH : ${path "lib/qt-6/qml"} \
                  --prefix QT_PLUGIN_PATH : ${path "lib/qt-6/plugins"}
                ln -s quickshell $out/bin/qs
              '';
            meta = { inherit (pkgs.quickshell.meta) description homepage license platforms; mainProgram = "quickshell"; };
          };
          python = pkgs.python3.withPackages (ps: with ps; [ dbus-python pygobject3 ]);
        });

      devShell = forAllSystems
        (system:
          let pkgs = nixpkgs.legacyPackages.${system}; in
          pkgs.mkShell rec {
            packages = with pkgs; [
	      # Only qsb: the full package propagates Qt's build inputs, whose older
	      # systemd-run shadows the system's and breaks `nh os switch`.
	      (runCommand "qsb" { } ''
	        mkdir -p $out/bin
	        ln -s ${lib.getExe' qt6Packages.qtshadertools "qsb"} $out/bin/qsb
	      '')
	      (python3.withPackages (ps: with ps; [ dbus-python pygobject3 ]))
            ];
          });
    };
}
