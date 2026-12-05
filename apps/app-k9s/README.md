# app-k9s

A pure-Redblue Kubernetes cluster TUI for browsing pods, container logs, exec
sessions, and resource metrics. It reads a kubeconfig, exported Kubernetes JSON,
or a live unauthenticated / proxied API endpoint, then renders a navigable
terminal workspace.

## Features

- Kubeconfig discovery from `$KUBECONFIG` or `~/.kube/config`, with cluster,
  context, user, namespace, token, and insecure-skip-TLS fields.
- Pod table with namespace, ready count, status, restart total, age, node, CPU,
  and memory columns.
- Pod status derivation for `Running`, `NotReady`, waiting reasons such as
  `CrashLoopBackOff`, terminated reasons, and `Terminating`.
- Resource quantity parsing for Kubernetes decimal units (`n`, `u`, `m`, `k`,
  `M`, `G`, ...) and binary units (`Ki`, `Mi`, `Gi`, ...), including
  `metrics.k8s.io` pod CPU/memory totals.
- Log viewer with Kubernetes RFC3339 timestamp stripping, severity detection,
  filtering, tailing, follow mode, and paging.
- Exec request builder for the Kubernetes WebSocket exec protocol, plus a
  deterministic exec-session model for input, output, byte counts, exit codes,
  and recorded transcript replay.
- Snapshot mode for a cluster exported as `pods.json`, `metrics.json`, and log
  files, so the TUI works fully offline.
- One-shot text and JSON output for scripts and health checks.

## Requirements

- Redblue 0.8.x (`rb` on `PATH`). The manifest targets language `0.2.0`.
- A Kubernetes kubeconfig, an exported snapshot, or a reachable proxy / API
  server.

## Run

From `apps/app-k9s`:

```sh
rb run src/app-k9s.rb --kubeconfig ~/.kube/config
rb run src/app-k9s.rb --snapshot ./cluster-snapshot
rb run src/app-k9s.rb --pods pods.json --metrics metrics.json --log app.log
rb run src/app-k9s.rb --server http://127.0.0.1:8001 --live --namespace default
rb run src/app-k9s.rb --pods pods.json --once
rb run src/app-k9s.rb --pods pods.json --metrics metrics.json --json
rb run src/app-k9s.rb --exec --server https://cluster:6443 \
  --namespace apps --pod web-0 --container web --command "sh -c ls"
rb run src/app-k9s.rb --exec --replay exec-transcript.txt
```

### Snapshot layout

`--snapshot DIR` reads:

```text
DIR/pods.json                 Kubernetes PodList or a single Pod
DIR/metrics.json              metrics.k8s.io PodMetricsList (optional)
DIR/logs/<namespace>/<pod>_<container>.log
DIR/logs/<namespace>/<pod>.log
DIR/logs/<pod>_<container>.log
DIR/logs/<pod>.log
```

`--pods FILE`, `--metrics FILE`, and `--log FILE` override individual paths.

### Kubeconfig and live mode

Without `--pods` or `--snapshot`, the app reads the selected kubeconfig context.
Add `--live` to fetch pods and metrics through Redblue's `network.get`. Because
Redblue does not expose custom request headers or TLS client options, live mode
is intended for unauthenticated endpoints such as `kubectl proxy`. Authenticated
cluster access and WSS/SPDY exec streams are tracked as core blockers in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Views

| View | Contents |
| --- | --- |
| Pods | Namespace, name, ready, status, restarts, age, CPU, memory, node |
| Metrics | Pod-level CPU and memory from `metrics.k8s.io` |
| Logs | Timestamped, severity-tagged lines for the selected pod |
| Exec | Exec request details and the session transcript |

## Keys

| Key | Action |
| --- | --- |
| `tab` / `[` | next or previous view |
| `j` / `down`, `k` / `up` | move the selection |
| `next` / `pgdn`, `prev` / `pgup` | page down or up |
| `g` / `home`, `end` | first or last row |
| `p` | pods view |
| `m` | metrics view |
| `l` / `Enter` | logs for the selected pod |
| `x` | exec session for the selected pod |
| `b` / `esc` | back to pods |
| `s` | cycle sort: name, namespace, status, age, cpu, memory, restarts |
| `f` | toggle log follow |
| `/TEXT` | filter rows or log lines |
| `:ns NAME` | select a namespace |
| `:all` | show all namespaces |
| `h` / `?` | toggle help |
| `c` | clear the message and filter |
| `r` / `Enter` | refresh |
| `q` | quit |

The Redblue core exposes line-oriented `input()` rather than raw key events, so
each key command is followed by `Enter`. The limitation is recorded in
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

## Layout

- `src/app-k9s.rb` — entry point; imports the core and starts the CLI.
- `src/modules/app_k9s_core.rb` — kubeconfig parsing, Kubernetes object and
  quantity parsing, logs, exec models, view state, renderer, and CLI.
- `src/modules/app_k9s_fixtures.rb` — test-only transport fixtures.
- `tests/app-k9s_test.rb` — deterministic parser, state, rendering, filesystem,
  and transport integration tests.
- `redblue.manifest` — project name, version, and language range used by `rb`.
- `rb.toml` — package metadata for repository tooling.
- `modules` and `tests/modules` — links to `src/modules` so the entry point and
  test harness import the same implementation.

## Test

From `apps/app-k9s`:

```sh
rb test
```

The suite covers kubeconfig parsing, pod and metrics parsing, quantity math,
log parsing/filtering/tailing, exec requests and sessions, navigation, sorting,
namespace and text filters, rendering, argument parsing, snapshot files, and a
stubbed transport for the live API path. It does not require a cluster or network
access.

## Notes

Redblue does not expose request headers, TLS client configuration, WebSocket
streaming, raw key events, or terminal sizing. app-k9s therefore separates the
parse/model/render layers from the transport so snapshot mode and recorded exec
sessions remain fully usable while authenticated live access and interactive
exec streaming are tracked as `[BLOCKED_BY_CORE]`.
