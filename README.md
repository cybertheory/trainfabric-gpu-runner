# Trainfabric HTTP GPU runner

Poll/claim GPU trials for [Trainfabric](https://github.com/cybertheory/trainfabric) `/auto` campaigns.

This repo is **only** the runner. No agent loop, no Box, no dashboard — just a small HTTP worker you run on any machine with a GPU (lab box, Spark node, rented cloud GPU).

```
┌─────────────┐     register / claim      ┌──────────────────┐
│  Your GPU   │ ◄──────────────────────► │ Trainfabric API  │
│  (this repo)│     heartbeat / complete │  (control plane) │
└─────────────┘                          └──────────────────┘
```

## 60-second setup

### 1. Register (once)

From any machine with your Trainfabric auth token:

```bash
export TF_API_URL=https://trainfabric-router.rishabhspro.workers.dev
export TF_TOKEN=<your Clerk JWT>

chmod +x register.sh
./register.sh home-gpu
# → runnerId: runner_…
# → token:    tfr_…   (shown once)
```

Or via MCP / skill (same account):

```
register_gpu_runner({ name: "home-gpu", capacity: "gpu:1" })
# → { runnerId, token, docker_run }
```

Or raw API:

```bash
curl -X POST "$TF_API_URL/runners/register" \
  -H "Authorization: Bearer $TF_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name":"home-gpu","capacity":"gpu:1"}'
```

### 2. Run on the GPU machine

```bash
git clone https://github.com/cybertheory/trainfabric-gpu-runner.git
cd trainfabric-gpu-runner
docker build -t trainfabric/gpu-runner .
docker run --rm \
  -e TF_API_URL=https://trainfabric-router.rishabhspro.workers.dev \
  -e RUNNER_TOKEN=tfr_… \
  trainfabric/gpu-runner
```

No Docker? Python 3.11+ and `git` are enough:

```bash
TF_API_URL=… RUNNER_TOKEN=tfr_… python3 gpu_runner.py
```

### 3. Point an agent at it

**Dashboard** → Agents → Configure agent → Compute → **Self-hosted HTTP runner** → paste `runnerId`.

**MCP / skill:**

```
start_auto({
  repo_url: "https://github.com/you/research-repo",
  protocol: { … },
  compute: { provider: "runner", runnerId: "runner_…" }
})
```

**REST:**

```bash
curl -X POST "$TF_API_URL/auto" \
  -H "Authorization: Bearer $TF_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "repoUrl": "https://github.com/you/research-repo",
    "protocol": { … },
    "compute": { "provider": "runner", "runnerId": "runner_…" }
  }'
```

Trials with `compute.provider: "runner"` stay pending until this process claims them. Modal is the managed alternative — pick one per campaign.

## What a trial does

1. Heartbeat + `POST /runners/claim`
2. Clone the campaign repo at the trial commit
3. Run `TRIAL_ENTRYPOINT` (default `python train.py`) under the protocol GPU budget
4. Read `metrics.json` → `{ "score": <number> }`
5. `POST /auto/:id/trials/:trialId/complete`

Your research repo owns the train/eval code. Keep the eval contract in `protocol.yaml` (immutable paths).

## Env

| Variable | Required | Default | Meaning |
|----------|----------|---------|---------|
| `TF_API_URL` | yes | — | Trainfabric API base |
| `RUNNER_TOKEN` | yes | — | Token from `/runners/register` |
| `POLL_SEC` | no | `10` | Seconds between claim polls |
| `WORKDIR` | no | `/tmp/tf-runner` | Scratch dir for clones |
| `TRIAL_ENTRYPOINT` | no | `python train.py` | Command run inside the trial repo |

## Security

- The runner token is a long-lived secret for *your* runners only. Store it like a password.
- Outbound HTTPS only — no inbound ports, no SSH from Trainfabric.
- Do not commit `RUNNER_TOKEN` to git.

## Docs

- Trainfabric agents: https://trainfabric.ai/docs/agents (or your deployed `/docs/agents`)
- Monorepo control plane: https://github.com/cybertheory/trainfabric

## License

MIT
