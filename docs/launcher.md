# Choice of launcher

Workspaces are launched by [Devsy](https://github.com/devsy-org/devsy). It reads a repository's `devcontainer.json` and creates the pod.

## Why not DevPod

[DevPod](https://github.com/loft-sh/devpod) is the project Devsy grew out of, and was the first choice. As of December 2026:

| | DevPod | Devsy |
| --- | --- | --- |
| Last commit | November 2025 | December 2026 |
| Last release of any kind | June 2025 | November 2026 |
| License | MPL-2.0 | MPL-2.0 |

A [question about whether DevPod is maintained](https://github.com/loft-sh/devpod/issues/1915) was closed for inactivity, which was felt to be an answer.

MPL-2.0 permits use, including commercial use. Its conditions apply to distributing modified copies of Devsy's own files, which this repository does not do.

## Returning to DevPod

Worth reconsidering if DevPod resumes regular releases. The chart works with either, because their Kubernetes providers take the same options. To switch:

1. Set `launcher.containerName` to `devpod`.
2. In `scripts/configure-devsy.sh`, replace `devsy provider set` with `devpod provider set-options`.

Existing workspaces do not carry over in either direction, and would need to be created again. The shared volume is unaffected.
