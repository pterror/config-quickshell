{
  inputs = {
    nixpkgs.url = github:nixos/nixpkgs/nixpkgs-unstable;
  };
  outputs = { self, nixpkgs }:
    let
      forAllSystems = with nixpkgs.lib; f: foldAttrs mergeAttrs { }
        (map (s: { ${s} = f s; }) systems.flakeExposed);
    in
    {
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
