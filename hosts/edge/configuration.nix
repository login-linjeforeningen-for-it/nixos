{...}: let
  vip = "10.30.0.40";
in {
  systemd.network.links = {
    "10-wan" = {
      matchConfig.PermanentMACAddress = "bc:24:11:26:03:ea";
      linkConfig.Name = "wan";
    };
    "10-su" = {
      matchConfig.PermanentMACAddress = "bc:24:11:c7:3a:00";
      linkConfig.Name = "su";
    };
  };

  networking = {
    useDHCP = false;
    interfaces.wan.useDHCP = true;
    interfaces.su.ipv4 = {
      addresses = [
        {
          address = "10.30.0.10";
          prefixLength = 24;
        }
      ];
      routes = [
        {
          address = "10.10.0.0";
          prefixLength = 16;
          via = "10.30.0.1";
        }
      ];
    };
    firewall = {
      allowedTCPPorts = [80 443];
      interfaces.su.allowedTCPPorts = [22];
    };
  };

  services.openssh.openFirewall = false;

  services.traefik = {
    enable = true;
    staticConfigOptions.entryPoints = {
      web.address = ":80";
      websecure.address = ":443";
    };
    dynamicConfigOptions.tcp = {
      routers = {
        web = {
          entryPoints = ["web"];
          rule = "HostSNI(`*`)";
          service = "web";
        };
        websecure = {
          entryPoints = ["websecure"];
          rule = "HostSNI(`*`)";
          service = "websecure";
        };
      };
      serversTransports.proxyv2.proxyProtocol.version = 2;
      services = {
        web.loadBalancer.servers = [{address = "${vip}:80";}];
        websecure.loadBalancer = {
          servers = [{address = "${vip}:443";}];
          serversTransport = "proxyv2";
        };
      };
    };
  };
}
