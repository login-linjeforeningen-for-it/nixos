{pkgs, ...}: {
  boot.initrd.availableKernelModules = ["ahci"];
  boot.blacklistedKernelModules = ["qxl"];
  boot.loader.grub.efiSupport = true;
  boot.loader.grub.efiInstallAsRemovable = true;
  environment.systemPackages = [pkgs.corosync-qdevice];
  systemd.packages = [pkgs.corosync-qdevice];
  systemd.services.corosync-qnetd.wantedBy = ["multi-user.target"];
  networking.firewall.allowedTCPPorts = [5403];
}
