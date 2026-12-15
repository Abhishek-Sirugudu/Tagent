# v2 Local Migration, Recovery, and Pre-Launch Checks

This guide describes local isolated verification tools; for the production upgrade order, see the [v2 Upgrade Guide](V2_UPGRADE.md). These tools do not connect to production servers, deploy applications, or replace existing configurations. `server/v2_ops.py` accepts only `tagent-v2-tests-mysql` and `tagent_workspace_isolation_test` in local Docker and is not a production deployment script. It will not auto-discover databases or fall back to a development database. The recovery target is fixed to a new `tagent_v2_restore_test`, refusing to overwrite if the target already exists.

## Migration Records

Run from the repository root (Python 3.10+, Docker CLI; no extra Python packages required):

```powershell
python docs/dev-ops/server/v2_ops.py manifest
python docs/dev-ops/server/v2_ops.py status
```

The default range is V064–V069. `manifest` only reads files; `status` creates the migration history table in the dedicated test database and reads records. Checksums are computed as SHA-256 over UTF-8 with BOM stripped and line endings normalized to LF, so line-ending differences will not trigger false positives while content changes are rejected. Existing SQL files and server `application-cloud.yml` are never modified.

When a new test database already has the pre-V063 base schema, `migrate` can execute V064–V069. Test databases that have already executed these versions manually should verify the actual schema first and then explicitly use `baseline`: it validates the created tables/columns and legacy Agent version backfill conditions, and records the current file checksums. Baseline is an operator-confirmed historical takeover and does not prove that the historically executed files were byte-for-byte identical to the current ones; it cannot be used to paper over historical differences of unknown origin.

```powershell
python docs/dev-ops/server/v2_ops.py baseline
python docs/dev-ops/server/v2_ops.py migrate
```

Execution records are saved in `tagent_schema_history`, and statement-by-statement checkpoints are saved in `tagent_schema_step`. MySQL DDL causes implicit commits, so failures do not claim whole-script rollback. After fixing dependencies for a clear SQL error, `migrate --retry-failed` can resume the same checksum version: skipping already-succeeded regular statements and replaying connection-scoped variables/prepared statements. Do not edit a failed version directly to bypass checksums; if a revision is truly needed, analyze the checkpoint and already-committed schema first, then fix it via a subsequent migration.

For scenarios such as network interruption or process disappearance where it cannot be determined whether the last statement was committed, the script refuses to resume automatically. Manual inspection of the checkpoint, schema, and data is required to decide on a remediation plan. Concurrent operations are guarded by a local process lock; legacy history-less migration scripts do not provide these guarantees and should not be run concurrently with this tool.

## MySQL Backup and Isolated Recovery

```powershell
python docs/dev-ops/server/v2_ops.py backup --backup-dir "$env:TEMP\tagent-v2-backup-new"
python docs/dev-ops/server/v2_ops.py restore-test --backup-dir "$env:TEMP\tagent-v2-backup-new"
```

Outputs `mysql.sql.gz` and `manifest.json` with checksums. The backup directory must be a new directory; restoration validates the source and digest first, rejecting inputs containing `USE`, database switches, or `DROP DATABASE` statements. Passwords are passed through the test container's existing environment and do not appear on the command line or in reports. Backups contain private data such as accounts and encrypted credentials and should be stored only in a personal controlled directory, never committed to the repository or published publicly.

This command backs up only MySQL. A complete rollback also requires the PostgreSQL vector database from the same write-quiesced point, Elasticsearch data/plugin dictionaries, application `/app/data` (original files, attachments, stats), the old image/JAR, configurations, and `MODEL_SECRET_MASTER_KEY`. Existing encrypted model credentials must retain the original master key; do not generate a random one on restart. The old JAR is not guaranteed to be compatible with new v2 data and should not be switched back directly while new data can still be written.

Isolated drills should verify failure SQL resume checkpoints, rejection of checksum changes, consistency between business records and migration history after recovery, and that the source database remains unaffected. Passing isolated MySQL recovery does not mean full-stack recovery of PostgreSQL, Elasticsearch, and application files has been verified; real data recovery requires separate drills.

## HTTPS and Secret Preflight Checks

Read-only inspection of the staging directory; existing `application-cloud.yml` and `nginx.conf` remain untouched:

```powershell
python docs/dev-ops/server/v2_preflight.py --root docs/dev-ops/server --jar PATH_TO_BUILT_JAR
```

Checks domain names, certificate SANs/validity, random 32-byte Base64 master key, persistent volumes, Compose exposed ports, Secure Cookie, and JAR pages. `--no-compose` is only for file checks without Docker and does not mean the port environment has been verified. `--sanitized-jar` checks that the final JAR to be published excludes private dev/test/prod configs. The script does not print secrets, start services, or migrate databases; failed items must be configured one by one before deployment, and production checks cannot be skipped simply because a production domain is not filled in locally.

Generate a **new** nginx configuration for review; refuses to overwrite if the output file already exists:

```powershell
python docs/dev-ops/server/v2_preflight.py --render-nginx "$env:TEMP\tagent-nginx-v2.conf" --domain YOUR_APPROVED_DOMAIN
```

Replace the example domain with the actual prepared domain. The template preserves ops-management entry authentication, rejects unknown `Host` headers, configures port 80 to HTTPS redirects, and sets up unbuffered SSE proxying; it applies only to deployments where clients connect directly to local nginx. If a CDN/LB sits in front, define the trusted proxy chain first before configuring real IP forwarding, and never blindly trust arbitrary incoming forwarding headers.

Template testing runs `nginx -t` using a temporary self-signed certificate and local `nginx:1.28-alpine`, with the container using `--network none` and no port mappings. Before go-live, actual certificate/private-key matching, DNS resolution and ICP filing status, HTTPS login and SSE/cancel/reconnect, backup recovery, and real provider connectivity must still be verified.

## Local Regression

```powershell
python -m unittest discover -s docs/dev-ops/server -p test_v2_ops.py -v
```

By default, only offline unit tests run. Real isolated MySQL drills require explicitly setting `TAGENT_OPS_INTEGRATION=1`; when the recovery target already exists, it will not be overwritten, so re-runs must inspect old drill artifacts first and arrange cleanup explicitly. HTTPS tests require `TAGENT_HTTPS_TEMPLATE_TEST=1`, a locally cached nginx image, and Python with `cryptography`; they will not pull images or activate domains automatically.
