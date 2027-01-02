# Doc Truyen (story reader)

Turns Vietnamese stories into audio. This cluster runs the web app and queue (`nghe`)
and the text fetcher (`tai-chu`). Fetched text is kept in MongoDB Atlas. Voice generation needs a GPU and runs on the
owner's PC: it connects out to `https://doctruyen.mrcute.space` and pulls work, so no port
is opened at home. Source, tests and image build are in the `doc-truyen` repository.

Release flow: WF-03 in `doc-truyen` builds and publishes one ARM64 image, then sends
`doc-truyen-release-requested`. `gitops-image-promotion` verifies it and pins the digest
here, and `reconcile-vps` deploys it.

## Invariants (checked by `scripts/validate-doc-truyen-manifests.sh`)

- At most 1 replica of each workload, `Recreate`. `nghe` owns the queue and its volume.
- `REQUIRE_AUTH=1`: the app refuses to start without a login password and worker token.
- Never delete the PVC or the `doc-truyen-prod` namespace: `local-path` deletes the data with them.

## Disk

The node disk is shared and `local-path` does not enforce claim sizes. Audio takes about
0.6 MB per minute. `nghe` stops taking work when less than `MIN_FREE_GB` is free on the node.

## Sign-in

`nghe` uses MrCute ID (`auth.mrcute.space`), the same accounts as TCE. The Auth service must run a release that
registers the `doc-truyen` client; older ones answer "not registered". `nghe` receives only the identity, never a
token that TCE accepts. Registration at MrCute ID is open and every account may listen. Only accounts with the
`ADMIN` role there can add or delete stories and change settings. To restrict listening too, set `ALLOW_EMAILS` (comma-separated) on `nghe`.

## Bring-up

Keep each step a separate PR:

1. Merge the onboarding PR. It creates the namespace only and updates the runner policy to v18.
2. Point DNS `doctruyen.mrcute.space` at the Traefik ingress. DNS is not managed here.
3. Check that the PAT in `RUNNER_REGISTRATION_PAT` has `Actions: read` on the private `doc-truyen`. Promotion
   uses it to verify the release run. Two secrets in the `production` Environment (Settings, Environments) are
   optional and can be added later:
   `DOC_TRUYEN_WORKER_TOKEN` (24+ random characters; if missing, one is generated on the VPS and kept) and
   `DOC_TRUYEN_MONGO_URL` (the `mongodb+srv://` string with its user; `readWrite` on `doc_truyen` is enough).
   With MongoDB, the VPS address must be in the Atlas access list.
4. Run `reconcile-vps` with `mode=apply`, `target_app=doc-truyen`, `provision_credentials=true`. It creates
   `ghcr-pull` and `doc-truyen-secrets` in the namespace. Run it again after changing a value, then restart `nghe`.
5. In `doc-truyen`, add the repository secret `PLATFORM_INFRA_TOKEN` (`Contents: write` and `Actions: read` on
   this repository) and run WF-03. The owner of `GHCR_READ_TOKEN` must be able to read the private package
   `doc-truyen/app`. If promotion fails on that check after the first publish, fix the access and rerun the
   failed promotion job. It pins the first real digest.
6. Add `- ../../apps/doc-truyen/overlays/prod` to `environments/prod/kustomization.yaml`, and keep the
   namespace line. This creates the volume and deploys the app.
7. For the voice worker on the PC, set `DOC_TRUYEN_WORKER_TOKEN`, repeat step 4, restart `nghe` and `tai-chu`, and start
   the worker with `SERVER=https://doctruyen.mrcute.space` and the same `WORKER_TOKEN`. Changing the token makes keys saved
   in the app's settings unreadable, so enter those again.

## Rollback

Revert the digest PR, or remove the overlay line from `environments/prod`. `kubectl apply` does not prune, so
removing the line leaves the last deployed version running; set `replicas: 0` through Git to stop it.
