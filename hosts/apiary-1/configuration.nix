{
  config,
  pkgs,
  ...
}: {
  # Single-node k3s cluster.

  services.k3s = {
    enable = true;
    role = "server";
    package = pkgs.k3s_1_35;

    clusterInit = true;

    extraKubeletConfig = {
      seccompDefault = true;
      podPidsLimit = 8192;
    };

    disable = [
      "traefik"
      "servicelb"
    ];
  };

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      6443 # Kubernetes API
    ];
  };

  systemd.services.k3s.restartTriggers = [
    config.environment.etc."rancher/k3s/config.yaml".source
    config.environment.etc."rancher/k3s/audit-policy.yaml".source
  ];

  environment.etc."rancher/k3s/config.yaml".text = ''
    etcd-s3: true
    etcd-s3-config-secret: k3s-etcd-s3
    etcd-snapshot-schedule-cron: "0 */6 * * *"
    etcd-snapshot-retention: 20
    etcd-snapshot-compress: true

    secrets-encryption: true

    tls-san:
      - apiary.login.no
      - 10.30.0.30
      - 10.30.0.188

    kube-apiserver-arg:
      - audit-policy-file=/etc/rancher/k3s/audit-policy.yaml
      - audit-log-path=/var/lib/rancher/k3s/server/logs/audit.log
      - audit-log-maxage=30
      - audit-log-maxbackup=10
      - audit-log-maxsize=100
  '';

  environment.etc."rancher/k3s/audit-policy.yaml".text = ''
    apiVersion: audit.k8s.io/v1
    kind: Policy
    omitStages:
      - RequestReceived
    rules:
      - level: None
        verbs: [get, list, watch]
        userGroups: [system:nodes, system:serviceaccounts]
      - level: None
        verbs: [get, list, watch]
        users: [system:kube-controller-manager, system:kube-scheduler, system:apiserver, system:kube-proxy]
      - level: None
        resources:
          - group: coordination.k8s.io
            resources: [leases]
      - level: Metadata
  '';
}
