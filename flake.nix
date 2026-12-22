{
  description = "NixOS-configuratie voor soevereine fleet-laptops";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, disko, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
    in
    {
      colmenaHive = pkgs.colmena.makeHive {
        meta.nixpkgs = pkgs;

        lab-client = {
          imports = [
            disko.nixosModules.disko
            ./hosts/lab-client
          ];

          deployment = {
            # Gebruik een vast beheeradres met DHCP-reservering; DNS is optioneel.
            # mDNS (.local) is bewust geen bootstrap-afhankelijkheid.
            targetHost = "192.168.2.121";
            targetUser = "root";
            tags = [ "lab" "laptop" ];
          };
        };
      };

      # Maak dezelfde nodes ook beschikbaar voor nixos-rebuild.
      nixosConfigurations = nixpkgs.lib.filterAttrs
        (_: value: value.class == "nixos")
        self.colmenaHive.nodes;

      checks.${system}.lab-client =
        self.nixosConfigurations.lab-client.config.system.build.toplevel;

      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          colmena
          git
          openssh
          openssl
          shellcheck
        ];
      };
    };
}
