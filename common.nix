{host, ...}: {
  imports = [
    ./disk-config.nix
    ./hardware-configuration.nix
    ./signoz.nix
  ];
  nix.settings.experimental-features = ["nix-command" "flakes"];
  networking.hostName = host;
  services.openssh.enable = true;
  services.qemuGuest.enable = true;
  services.wazuh-agent = {
    enable = true;
    manager.host = "54.37.233.253"; # secbee
    agentAuthPasswordFile = "/var/lib/wazuh-authd.pass";
  };
  services.opkssh = rec {
    enable = true;
    providers = {
      authentik = {
        issuer = "https://authentik.login.no/application/o/jumpbox/";
        clientId = "uV8fAROsKRWXEn09ovLRDA5Xa5GPZ7AX92isC3jl";
      };
    };
    authorizations = [
      {
        user = "tekkom";
        principal = "oidc:groups:TekKom";
        inherit (providers.authentik) issuer;
      }
    ];
  };
  security.sudo.wheelNeedsPassword = false;
  users.users = {
    tekkom = {
      isNormalUser = true;
      extraGroups = ["wheel"];
    };
    builder = {
      openssh.authorizedKeys.keys = [
        (builtins.readFile
        ./id_ed25519.pub)
      ];
      isNormalUser = true;
      extraGroups = ["wheel"];
    };
  };
  nix.settings.trusted-users = [
    "builder"
  ];
  system.stateVersion = "25.11";
}
