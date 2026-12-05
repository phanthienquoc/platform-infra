# ESP32 OTA production service

Namespace: `iot-prod`  
Public origin: `https://ota.mrcute.space`

## Runtime prerequisites

Provision the namespace Secret `esp32-ota-secrets` outside Git with:

- `DATABASE_URL`: PostgreSQL connection string (TLS required for remote PostgreSQL).
- `OTA_ADMIN_TOKEN`: at least 32 random bytes encoded as a high-entropy bearer token.

The API creates its schema on startup. The firmware PVC uses the cluster's `local-path` StorageClass and is intentionally single-replica / Recreate. Back up the database and PVC together.

## DNS and TLS

Create an A/AAAA record for `ota.mrcute.space` pointing to the production Traefik ingress endpoint. cert-manager requests the certificate using `letsencrypt-prod`. DNS is not managed by this repository.

## First-time provisioning

After the API is healthy, register a device and publish a firmware release using the admin API documented in the ESP32 repository's `ota-api/README.md`. Do not commit device tokens, admin tokens, database credentials, or CA private keys.

## Rollout

This workload is included in `environments/prod` and follows the existing production reconciliation workflow. No direct operator-shell apply is part of the normal release process.
