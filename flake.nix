{
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        IMAGE = "localhost/ckardaris.com";
        buildInputs = with pkgs; [
          fd
          github-cli
          just
          python313
          python313Packages.feedgen
          python313Packages.markdown
          python313Packages.pyyaml
          ruff
          svgcleaner
        ];
      };
    };
}
