{
  # DevOps shells: the cloud and cluster tools for one environment, pinned, and gone from the PATH when you leave.
  # Nothing is installed on the system; the first entry downloads, later ones are instant (until a garbage collection).
  #
  #   ops enter prod ; ops enter staging          (bin/ops: a gcloud config dir and a kubeconfig per environment)
  #   nix develop <dotfiles>/devops#default        the bare shell (no environment wired up)
  #
  # Two environments side by side never cross: each keeps its own gcloud login, project and application-default creds
  # (CLOUDSDK_CONFIG, plus GOOGLE_APPLICATION_CREDENTIALS for sops / Terraform, which ignore it) and its own cluster
  # contexts (KUBECONFIG), all set per environment by `ops` before the shell
  # starts. First time into a new one: `gcloud auth login` (and `gcloud auth application-default login` for Terraform
  # and the client libraries).
  description = "DevOps shells (per-environment gcloud / kube)";

  # the system's own nixpkgs (the registry's), so nothing is fetched twice
  inputs.nixpkgs.url = "nixpkgs";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      # gcloud with the GKE auth plugin baked in (kubectl needs it to talk to a cluster)
      gcloud = pkgs.google-cloud-sdk.withExtraComponents [
        pkgs.google-cloud-sdk.components.gke-gcloud-auth-plugin
      ];
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        name = "devops";
        packages = with pkgs; [
          # cloud (new — not installed system-wide; the CLOUDSDK_CONFIG-per-environment driver)
          gcloud            # gcloud, gsutil (+ the GKE auth plugin)
          # clusters / GitOps
          kubectl
          kubernetes-helm   # helm
          k9s               # the cluster TUI
          argocd
          # infrastructure as code: Terraform through tenv, which runs the version each repo asks for
          # (.terraform-version or required_version) and fetches it on first use, so state never gets stamped with a
          # newer Terraform than the team's
          tenv              # terraform, tofu (the proxies) + tenv
          (tflint.withPlugins (p: [ p.tflint-ruleset-google ]))   # a repo turns the rules on in .tflint.hcl
          terraform-ls      # the editor's language server (helix, started from this shell)
          terraform-docs
          trivy             # config scan: public buckets, open firewalls (tfsec's successor); images and k8s too
          # configuration management
          ansible
          # secrets
          sops
          age
          # backup / object storage
          restic
          rclone
          backblaze-b2      # b2
          # dns / data
          dig               # (dnsutils)
          jq
          yq-go             # yq (new helper; pairs with k8s yaml)
          bunny
        ];
        # kubectl talks to GKE through the auth plugin baked into gcloud
        USE_GKE_GCLOUD_AUTH_PLUGIN = "True";
        TENV_AUTO_INSTALL = "true";
        shellHook = ''
          # providers downloaded once for every repo and environment (binaries, no credentials)
          export TF_PLUGIN_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/terraform-plugins"
          mkdir -p "$TF_PLUGIN_CACHE_DIR"
          echo "devops''${OPS_ENV:+ · $OPS_ENV}  ·  CLOUDSDK_CONFIG=''${CLOUDSDK_CONFIG:-~/.config/gcloud}  ·  KUBECONFIG=''${KUBECONFIG:-~/.kube/config}"
          echo "  gcloud / gsutil · kubectl / helm / k9s · terraform (tenv) / tflint · jq / yq   —   first time in: gcloud auth login"
        '';
      };
    };
}
