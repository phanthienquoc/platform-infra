# OTA platform implementation notes

- Never commit Kubernetes Secret objects or credential values.
- Keep the API single-replica while firmware artifacts use a ReadWriteOnce local-path PVC.
- Keep image references immutable (commit SHA or digest).
- Production changes must go through environments/prod and reconcile-vps.
