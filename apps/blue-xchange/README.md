# Blue worker (Telegram copier + Binance signals)

One worker process that owns a logged-in Telegram **user session** on the
`blue-data` volume. The application runbook, including the pre-deploy checklist
and the Compose cutover commands, is `docs/deployment.md` in `blue-xchange`.

## Invariants (checked by `scripts/validate-blue-manifests.sh`)

- At most 1 replica, `Recreate`. Two processes on one session can get it revoked
  and would both trade the same signal.
- `session-guard` initContainer, readiness probe and 60s grace period stay in place.
- Never delete the `blue-data` PVC or the `blue-prod` namespace: `local-path`
  deletes the Telegram login with them.

## Bring-up

`environments/prod` lists only `apps/blue-xchange/namespace` at first. Until the
overlay is listed too, releases only pin a digest and nothing is deployed. Keep
each step a separate PR:

1. Merge the onboarding PR. It creates the namespace only.
2. Run `reconcile-vps` with `mode=apply`, `target_app=blue-xchange`,
   `provision_credentials=true` to create `ghcr-pull` in the namespace.
3. Run WF-03 in `blue-xchange`. It pins the first real digest.
4. Add `- ../../apps/blue-xchange/overlays/prod` to `environments/prod/kustomization.yaml`.
   This creates the volume and the Deployment at 0 replicas.
5. Stop the Compose worker, create `blue-app-secrets`, load the session.
6. Set `replicas: 1`.

## Rollback

Revert the digest PR, or set `replicas: 0`. Wait for the pod to be gone before
starting Compose again.
