# Housing Authority

The Housing Authority assigns accommodation to development environments within the cluster. Units are private, identical, and available immediately, subject to availability. Keys are held centrally and issued to all residents, who are asked not to think about this too carefully.


## What is provided

A Helm chart, [`charts/housing-authority`](charts/housing-authority), which prepares a namespace to receive devcontainers launched by [Devsy](https://www.devsy.sh):

- **The shared volume.** One `~/.claude` and one set of dotfiles, mounted into every workspace. Residents log in once.
- **The sync.** A Job that copies configuration from the [Quartermaster's](https://github.com/FishSlappedMayhem/quartermaster) image onto that volume at each install and upgrade. No copy is kept in this repository.
- **The secrets.** Image pull credentials and the environment variables every workspace receives. The chart declares the keys. The values arrive at deployment.
- **The identities.** A ServiceAccount for workspaces and, if asked, a role for those permitted to create them.
- **The tenancy agreement.** A ConfigMap of Devsy provider options, including the pod template, so that a client needs to know only which cluster it is addressing.
- **A NetworkPolicy** that declines visitors.

## Division of responsibilities

The chart uses only core Kubernetes APIs, and refers to everything else by name.

| Layer | Contents | Where it lives |
| --- | --- | --- |
| Generic | Whatever is identical in every cluster | The chart |
| Cluster values | The names and sizes that differ | `clusters/<name>.yaml`, or `--set` in CI |
| Cluster prerequisites | Whatever needs a cloud API, an additional controller, or an administrator | Outside this repository |
| Workspace | Image, tools and ports for one project | That project's `devcontainer.json` |

When it is unclear where something belongs: if it needs a custom resource or a cloud account, it is a prerequisite, and the chart accepts its name.

No ingress, DNS or certificates are required. Devsy reaches workspaces through the Kubernetes API, so anyone who can reach the API can reach their workspace.

The choice of Devsy, and the standing of DevPod, are recorded in [docs/launcher.md](docs/launcher.md).

## Before you install

The cluster must already have:

1. **Storage that several pods can write to** (`ReadWriteMany`), such as NFS, Filestore on GKE, or EFS on EKS. A cluster with one node can use any storage it has: see [`clusters/single-node.yaml`](clusters/single-node.yaml). The storage must permit `chown`, or present its files as owned by `workspace.uid`.
2. **Images with the expected home.** Workspaces mount dotfiles into `~/.config` and `~/.ssh`, so a project's image must have both, owned by the workspace user. Images based on the Quartermaster's do.
3. **Permission for privileged pods**, only if a project uses the docker-in-docker feature. Some managed clusters refuse them.

## Installation

```bash
cp clusters/example.yaml clusters/<name>.yaml   # then edit

helm upgrade --install housing-authority charts/housing-authority \
    --kube-context <context> --namespace housing-authority --create-namespace \
    --values clusters/<name>.yaml --wait --wait-for-jobs

devsy provider add kubernetes                   # once per machine
scripts/configure-devsy.sh <context>
devsy workspace up github.com/<owner>/<repo>
```

The namespace is created by `--create-namespace` rather than by a template in the chart. Helm keeps its own records in the namespace, so it must exist first, and a namespace belonging to the chart would be deleted on uninstall along with the shared volume.

Wait for the sync to finish before creating the first workspace, since workspaces mount the files it writes.

To issue new configuration to every workspace, run the same `helm upgrade` again. Changes made inside a workspace to a file the Quartermaster also issues will be overwritten at that point. `settings.json` is merged instead, with the Quartermaster prevailing where the two disagree.

Uninstalling leaves the shared volume in place, as it contains the login. It may be deleted by hand, by someone who is sure.

## Secrets

The keys are listed under `secrets` in [`values.yaml`](charts/housing-authority/values.yaml). Values are supplied on standard input, which keeps them out of the repository and the process list. In CI, the variables come from the CI system's own secret store:

```bash
jq -n '{secrets: {
    env: {GITHUB_TOKEN: (env.WORKSPACE_GITHUB_TOKEN // ""), SSH_PRIVATE_KEY_GITHUB: (env.WORKSPACE_SSH_KEY // "")},
    registry: {username: (env.REGISTRY_USERNAME // ""), password: (env.REGISTRY_PASSWORD // "")}
}}' | helm upgrade --install housing-authority charts/housing-authority \
    --kube-context <context> --namespace housing-authority --create-namespace \
    --values clusters/<name>.yaml --values - --wait --wait-for-jobs
```

Later upgrades may omit them, and the cluster keeps what it has. The `// ""` matters: a variable that is not set would otherwise arrive as `null`, which Helm takes as an instruction to remove the key. This relies on Helm reading the cluster, so tools that only render the chart, such as Argo CD, should name their own Secrets in `existingSecrets` instead. A running workspace sees a changed value once it is recreated. `helm rollback` restores the values from the older release, so supply current ones again afterwards.

A project's own `.env` file remains the project's affair. It is not shared, and belongs inside that workspace.

## Security

Every workspace can read the shared login, and so can anyone able to open a shell in one. Install one release per person, in separate namespaces, rather than sharing a release between people.

## Development

```bash
helm lint charts/housing-authority
test/sync-test.sh
test/chart-test.sh
```
