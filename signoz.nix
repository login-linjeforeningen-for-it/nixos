{
  config,
  host,
  lib,
  pkgs,
  ...
}: {
  services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-releases.otelcol-k8s;
    settings = {
      extensions.file_storage = {
        directory = "/var/lib/opentelemetry-collector";
        create_directory = true;
      };

      receivers = {
        journald = {
          priority = "info";
          start_at = "end";
          convert_message_bytes = true;
          storage = "file_storage";
          operators = [
            {
              type = "severity_parser";
              parse_from = "body.PRIORITY";
              overwrite_text = true;
              mapping = {
                fatal = ["0" "1" "2"];
                error = "3";
                warn = "4";
                info = ["5" "6"];
              };
            }
            {
              type = "move";
              from = "body.SYSLOG_IDENTIFIER";
              to = "attributes.identifier";
              "if" = "body.SYSLOG_IDENTIFIER != nil";
            }
            {
              type = "move";
              from = "body.MESSAGE";
              to = "body";
            }
            {
              type = "filter";
              expr = ''attributes.identifier == "traefik" and body matches "connection reset by peer"'';
            }
          ];
        };
        host_metrics = lib.mkIf (!config.services.k3s.enable) {
          collection_interval = "60s";
          scrapers = {
            cpu = {};
            load = {};
            memory = {};
            disk = {};
            filesystem.include_mount_points = {
              match_type = "strict";
              mount_points = ["/"];
            };
            network = {
              metrics."system.network.connections".enabled = false;
              exclude = {
                match_type = "strict";
                interfaces = ["lo"];
              };
            };
          };
        };
      };

      processors = {
        "transform/mask" = {
          error_mode = "propagate";
          log_statements = [
            ''set(log.body, "[dropped: not text]") where not IsString(log.body)''
            ''replace_pattern(log.body, "\\x1b\\[[0-9;]*m", "")''
            ''replace_pattern(log.body, "\\?[^\\s\"]*", "?[masked]")''
            ''replace_pattern(log.body, "eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+(\\.[A-Za-z0-9_-]*)?", "[jwt]")''
            ''replace_pattern(log.body, "(?i)\\b(bearer|basic)\\s+[^\\s\",]+", "$$1 [masked]")''
            ''replace_pattern(log.body, "(?i)([a-z0-9_-]*(?:password|passwd|secret|token|api_?key|authorization|cookie)[a-z0-9_-]*[\"']?\\s*[:=]\\s*)(\"[^\"]*\"|'[^']*'|[^\\s,}]+)", "$$1[masked]")''
            ''replace_pattern(log.body, "[A-Za-z0-9._%+-]+(@|%40)[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "[email]")''
            ''replace_pattern(log.body, "\\b(\\d{1,3}\\.\\d{1,3}\\.\\d{1,3})\\.\\d{1,3}\\b", "$$1.0")''
            ''replace_pattern(log.body, "\\b[0-9a-fA-F]{1,4}(:[0-9a-fA-F]{1,4}){7}\\b", "[ipv6]")''
            ''replace_pattern(log.body, "\\b[0-9a-fA-F]{1,4}(:[0-9a-fA-F]{1,4}){0,6}::([0-9a-fA-F]{1,4}(:[0-9a-fA-F]{1,4}){0,6})?", "[ipv6]")''
            ''replace_pattern(log.body, "[A-Za-z0-9_-]{32,}", "[long]")''
          ];
        };
        resource.attributes = lib.mapAttrsToList (key: value: {
          inherit key value;
          action = "upsert";
        }) {
          "host.name" = host;
          "deployment.environment" = "prod";
        };
        "resource/journal".attributes = [
          {
            key = "service.name";
            value = "journal";
            action = "upsert";
          }
        ];
      };

      exporters.otlp_http = {
        endpoint = "http://10.30.0.42:4318";
        retry_on_failure.max_elapsed_time = 0;
        sending_queue = {
          storage = "file_storage";
          batch.flush_timeout = "10s";
        };
      };

      service = {
        extensions = ["file_storage"];
        telemetry.metrics.level = "none";
        pipelines = {
          logs = {
            receivers = ["journald"];
            processors = ["transform/mask" "resource" "resource/journal"];
            exporters = ["otlp_http"];
          };
          metrics = lib.mkIf (!config.services.k3s.enable) {
            receivers = ["host_metrics"];
            processors = ["resource"];
            exporters = ["otlp_http"];
          };
        };
      };
    };
  };
}
