# Housing Authority

The Housing Authority assigns accommodation to development environments within the cluster. Units are private, identical, and available immediately, subject to availability. Keys are held centrally and issued to all residents, who are asked not to think about this too carefully.


## What is provided

A Helm chart, [`charts/housing-authority`](charts/housing-authority), which prepares a namespace to receive devcontainers launched by [DevPod](https://devpod.sh):

- **The shared volume.** One `~/.claude` and one set of dotfiles, mounted into every workspace. Residents log in once.
- **The sync.** A Job that copies configuration from the [Quartermaster's](https://github.com/FishSlappedMayhem/quartermaster) image onto that volume at each install and upgrade. No copy is kept in this repository.
- **The identities.** A ServiceAccount for workspaces and, if asked, a role for those permitted to create them.
- **The tenancy agreement.** A ConfigMap of DevPod provider options, including the pod template, so that a client needs to know only which cluster it is addressing.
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

No ingress, DNS or certificates are required. DevPod reaches workspaces through the Kubernetes API, so anyone who can reach the API can reach their workspace.

## Before you install

The cluster must already have:

1. **Storage that several pods can write to** (`ReadWriteMany`), such as NFS, Filestore on GKE, or EFS on EKS. Failing that, set `shared.accessMode` to `ReadWriteOnce` and use `workspace.nodeSelector` to keep every workspace on one node. The storage must permit `chown`, or present its files as owned by `workspace.uid`.
2. **Credentials for the base image**, if it is private: an image pull Secret, named in `imagePullSecrets`.
3. **Permission for privileged pods**, only if a project uses the docker-in-docker feature. Some managed clusters refuse them.

Environment variables for workspaces, such as `GITHUB_TOKEN`, belong in a Secret named by `workspace.envSecret`. A project's `.env` file does not reach the cluster, because DevPod ignores `runArgs` there.

## Installation

```bash
cp clusters/example.yaml clusters/<name>.yaml   # then edit

helm upgrade --install housing-authority charts/housing-authority \
    --kube-context <context> --namespace devpod --create-namespace \
    --values clusters/<name>.yaml --wait --wait-for-jobs

devpod provider add kubernetes                  # once per machine
scripts/configure-devpod.sh <context>
devpod up github.com/<owner>/<repo>
```

Wait for the sync to finish before creating the first workspace, since workspaces mount the files it writes. If the Quartermaster's `cluster/devpod/` manifests were applied to this cluster earlier, Helm will decline to adopt their ServiceAccount until told otherwise with `--take-ownership`.

To issue new configuration to every workspace, run the same `helm upgrade` again. Changes made inside a workspace to a file the Quartermaster also issues will be overwritten at that point. `settings.json` is merged instead, with the Quartermaster prevailing where the two disagree.

Uninstalling leaves the shared volume in place, as it contains the login. It may be deleted by hand, by someone who is sure.

## Security

Every workspace can read the shared login, and so can anyone able to open a shell in one. Install one release per person, in separate namespaces, rather than sharing a release between people.

## Development

```bash
helm lint charts/housing-authority
test/sync-test.sh
```
