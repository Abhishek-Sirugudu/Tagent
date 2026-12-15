# Single-Node Deployment

This directory is independent of the existing development Compose setup. It includes the application, MySQL, Redis, PGVector, Elasticsearch, Logstash, Kibana, Prometheus, Grafana, Jaeger, Node Exporter, Grafana MCP, CSDN MCP, WeChat MCP, Dianping MCP, and MarkItDown. CSDN and WeChat MCPs are started on demand via the `optional-publish` profile; the three database management tools are started on demand via the `maintenance` profile and bind only to the server loopback address.

## Implemented Account Rules

- MySQL `admin_user.role` is the authoritative source of roles: `ADMIN` or `USER`. V061 only promotes the existing `admin`; it does not reset its password, create a default admin, or promote other legacy users to admin.
- The home page supports registration, and newly registered users are fixed as `USER`; new passwords use BCrypt, and legacy accounts have their password hashes upgraded upon successful login.
- Login sessions are stored in Redis via Spring Session under namespace `tagent:login` with an 8-hour idle expiration. The session contains `userId`, `username`, `role`, `isAdmin`, and the Spring Security context. The browser only stores an HttpOnly session cookie; `localStorage` is used solely for UI display and does not participate in authentication.
- Every authenticated request re-verifies status and role in MySQL; disabling an account or changing its role invalidates old sessions. Logging out deletes the session. Write requests such as POST require a CSRF token.
- Regular users can chat, use their own memory/RAG, create background tasks, use **EvalOps**, and build their own Fixed / Auto / Flow Agents in "My Agents", binding MCP connections and loading tools on demand at runtime. EvalOps datasets and their versions, runs, results, and Judges are isolated by owner.
- New background tasks use auto-routing by default and do not inherit the Agent selected on the chat page; task cards can specify an Agent independently. Each time an auto task triggers, it enters unified routing using the actual action instruction.
- Existing tasks retain their original execution mode. Selecting "Auto" in Task Center, saving, and confirming enablement switches them without requiring a database migration. The actual Agent/strategy in trigger records is read from the run snapshot; once the snapshot expires, it displays no routing record available.
- Logged-in users can view their own data through Observe and MCP Observation; admins can explicitly toggle site-wide scope. Site stats, Agent management configuration, admin APIs, and external observability consoles are restricted to `ADMIN`. Both hidden entry points and backend validation are enforced.
- V061 also records ownership of legacy sessions, and subsequent session creation registers ownership atomically to prevent guessing another user's `sessionId`; composite session IDs and `runId` also undergo ownership checks.

## Capacity Boundaries

The default configuration sets memory limits on each container and scales down the JVM heap, database connection pools, and thread pools. Container limits do not equal resident usage, nor do they represent the actual remaining capacity of the host. After deployment, verify memory, latency, and OOM behavior when document ingestion, concurrent Agents, EvalOps, and stdio MCPs run simultaneously; do not treat swap as normal usable memory.

## Local Preparation

1. Stop the application and back up current MySQL, then inspect migrations already applied on the target database. For legacy environments, check for duplicate usernames first, then execute only the missing V061, V062, and V063 in order; **each script must be executed only once, and the entire file must not be re-run if columns already exist or partial failure occurs.** Before V062, verify the enabled `admin` user and legacy config ownership; before V063, verify all eligible admin original Agents and 11 MCP IDs to be made public. For full instructions, see [Personal Agent Workspace Migration Order](../USER_AGENT_WORKSPACE.md#local-and-production-migration-order). Fresh exports should include these schemas; when upgrading an existing server, migrate the target database directly instead of re-importing the dev database.
2. Package from the repository root: `mvn -pl ai-agent-station-study-app -am "-Dmaven.test.skip=true" package`. Complete tests first, then use this command to package while skipping tests; build on a dev machine or CI rather than running Maven on a low-memory server.
3. Export current MySQL and PGVector: `python docs/dev-ops/server/export_data.py`. You can specify container names via `--mysql` and `--postgres`. The export contains business data and third-party credentials and is saved only in the git-ignored `import/` directory; the script refuses to overwrite existing SQL files.
4. Inspect `import/mcp-migration-report.json`, fix any blockers, and re-run `prepare_mcp.py`. This converts `cmd /c`, Windows script paths, and in-container service addresses, and removes local loopback proxies. The filesystem MCP only allows `/app/data/workspace`. The generated SQL is for the server and does not modify dev-machine MCP configs.
5. Transfer the JAR, project files needed for building, this directory, and the private export to the server over SSH. If there are local images/attachments, separately migrate the corresponding directories under project `data/` into the `app-data` volume; for OSS assets, keep the original config and access credentials. Old run snapshots in Redis are not migrated by default; users log in again.

## Checklist for Upgrading an Existing Server to v2

The following are pre-launch checklist items and do not execute deployment automatically; on existing environments, do not re-import the dev database or overwrite the server's existing `.env`, Compose, or cloud configs.

- Check schemas up to V078 on top of the V062/V063 baseline, and **execute only scripts not yet applied** in version order. V065 and V069 contain non-idempotent `CREATE TABLE` statements; inspect first if tables already exist, partial execution occurred, or history is unclear. Instances that have completed V075 should follow [v2.3.0 Upgrade Steps](../V2_UPGRADE.md#v230-upgrade) to execute V076–V078. See [Migration Records](../V2_LOCAL_OPERATIONS.md#migration-records) for the file list and checksum commands. Note that the migration, backup, and restore commands in `v2_ops.py` are strictly for dedicated isolated test databases and **are not production migration commands**.
- Personal model connections require a persistently saved `MODEL_SECRET_MASTER_KEY`, which is a random 32-byte Base64 string; it must not be regenerated on restart. Personal key features are unavailable when unconfigured. See [Model Connections Guide](../MODEL_CONNECTIONS.md) for configuration, backup, and rotation boundaries.
- Prepare consistent point-in-time backups of MySQL, PostgreSQL, Elasticsearch, application `/app/data`, old images/JARs, and configurations during the same write pause, and store the master key separately and securely. Having only a MySQL backup does not equal a full rollback; once the new version has written data, you cannot assume the old JAR can simply resume running. See [Backup and Isolated Recovery](../V2_LOCAL_OPERATIONS.md#mysql-backup-and-isolated-recovery).
- Standard Maven JARs bundle private dev/test/prod configurations and should be managed as private files, never as public attachments. The Dockerfile in this directory strips these configs in a multi-stage build; the verification target must be **the JAR extracted from the final image**. Append `--sanitized-jar` to the read-only command in [HTTPS and Key Preflight](../V2_LOCAL_OPERATIONS.md#https-and-key-preflight) to confirm private configs have been removed. Even after passing preflight, you must still verify login, SSE, cancel/reconnect, MCP, and model connectivity in the live environment.

## Migrated Tasks and Optional MCPs

After importing and before starting the application, inspect `ai_background_task` and `ai_agent_task_schedule`: pause any tasks not intended to run in the new environment first so copied scheduled tasks do not trigger automatically. Re-enable each task only after confirming its configuration and credentials.

CSDN and WeChat MCPs are not started by default. When using sample data, set `status` to `0` for the corresponding `mcp_id`s (`5001`, `5002` in the sample) in `ai_client_tool_mcp`; for custom data, check against actual tool IDs. Once images and credentials are ready, start them via `docker compose --profile optional-publish up -d mcp-server-csdn-app mcp-server-weixin-app`, then enable the corresponding tools.

Grafana MCP requires creating a service account and token in Grafana and filling in `GRAFANA_SERVICE_ACCOUNT_TOKEN`; the Viewer role suffices for read-only queries. Templates use domestic mirror addresses; application APT and MarkItDown pip download sources can be adjusted via build args `DEBIAN_MIRROR` and `PIP_INDEX_URL`, respectively.

## Server Preparation

Use Linux with Docker Engine / Compose v2 support. Install Python 3 and configure Docker; set `vm.max_map_count=262144` on the host as required by Elasticsearch. Prepare a domain name and valid HTTPS certificates placed at `certs/fullchain.pem` and `certs/privkey.pem`.

Copy `.env.example` to `.env` and configure the domain, random database passwords, model/embedding credentials, and any required third-party tool credentials. Restrict file permissions so only the deployment account can read it. **Credentials for chat models and most MCPs also come from the MySQL export; editing `.env` alone does not complete migration.**

Open only ports 80 and 443 in the cloud firewall; allow SSH only from your own source IP. Compose does not publish database, MCP, application, or Actuator ports. On the server, internal management port 9091 exposes only health/Prometheus to the container network, while the public ingress rejects `/actuator`.

Run in this directory:

```bash
python3 preflight.py
bash bootstrap.sh
docker compose ps
docker compose stats --no-stream
```

Preflight does not print secrets and aborts if domains, credentials, certificates, exports, or valid MCP configs are missing. Initial import only targets an empty database; never run `docker compose down -v`, as this deletes persistent data.

## Access Endpoints

| Path | Permission |
| --- | --- |
| `/index.html` | Registration and login |
| `/memory.html` | Logged-in user's memory |
| `/eval.html` | Logged-in user's EvalOps |
| `/user-agents.html` | Logged-in user's Agent builder and MCP connection management |
| `/observe.html` | Logged-in user's own LLM observations; admins can toggle site-wide scope |
| `/observe-mcp.html` | Logged-in user's own MCP observations; admins can toggle site-wide scope |
| `/admin-stats.html` | Admin only; site PV / UV / new registration statistics |
| `/agent-config.html` | Admin only; Agent configuration |
| `/ops/grafana/` | Admin session verification followed by login via Grafana auth proxy |
| `/ops/kibana/` | Admin session verification |
| `/ops/jaeger/` | Admin session verification |
| `/ops/prometheus/` | Admin session verification |

Database maintenance tools can be started via `docker compose --profile maintenance up -d phpmyadmin pgadmin redis-admin` and accessed over an SSH tunnel while retaining their respective database authentication. They have no public ports that bypass application authentication.

## Post-Launch Verification

- Domain, certificates, outbound model connectivity, and third-party MCP authorization in `.env` must be verified in the live environment. Dianping MCP also depends on an independent HMDP backend; this repository includes the MCP adapter, not that business backend. Set `HMDP_API_URL` to its actual reachable address.
- Google Calendar credentials are converted and stored in private `import/calendar/`. Authorization tokens must be migrated separately or re-authorized; this directory must allow container UID 1000 to update tokens, and the client secret file is not equivalent to completed user authorization.
- When copying only the JAR, EvalOps can run evaluations, but the source fingerprint/Tag feature is marked `CAPTURE_UNAVAILABLE`; when that feature is needed, place a Git checkout matching the build on the server, install git, and configure `eval.ops.git.repository-path`. Do not treat a mismatched code directory as evidence for the current build.
- Current images follow the project's existing component series; verify pulls, builds, and version compatibility before release. Different networks and existing data versions still require separate verification, and successful image startup does not guarantee successful MCP business calls.
- Newly registered regular users: can use public Agent copies, build their own Agents, view their own LLM/MCP observations, and create their own evaluation sets; they cannot read or modify other users' configs, evaluation sets, sessions, or memories, nor access site-wide observations, site stats, or admin APIs. `admin` keeps its original username/password login.
- Verify continuous SSE output, refresh/reconnect, cancellation, invalidation of old cookies after logout, and Redis login session recovery after app restart. Check `docker inspect` for `OOMKilled` and inspect logs to confirm capacity headroom before inviting users.

References: Login sessions use [Spring Security explicit persistence](https://docs.spring.io/spring-security/reference/servlet/authentication/session-management.html); MarkItDown's [official HTTP/SSE startup instructions](https://github.com/microsoft/markitdown/tree/main/packages/markitdown-mcp) are used for the internal container service.

## Subsequent Updates

### Admin Site Statistics (PV, Estimated UV, New Registrations)

`/admin-stats.html` displays today's metrics and trends for the last 7/30 Beijing-time calendar days via endpoint `GET /api/v1/observe/site-stats?days=7`, accessible only to `ADMIN`. No new database tables were added:

- PV: GoAccess aggregates GET 200/304 requests to home page `/` and `/index.html` (including query parameters). Excludes APIs, static assets, admin pages, and bots recognized by GoAccess; admin visits are also counted.
- Estimated UV: GoAccess deduplicates by IP + User-Agent per day. This is not a real-name user count, so do not sum daily UVs as cross-day unique visitors; requests served entirely from browser cache cannot be counted from logs.
- New Registrations: Queries existing accounts directly by `admin_user.create_time`; includes accounts created/imported by admins while preserving original creation dates, and deleting accounts affects historical counts. The deployment template uses `Asia/Shanghai` as the application timezone, and historical DATETIME values must follow this convention.

The application writes COMBINED format logs to `/app/data/access-logs/access.YYYY-MM-DD.log` with 30-day retention.
On first run (or upgrade from an older version), the collector script recalculates available logs for the last 30 days; thereafter it only recalculates today, backfills yesterday after midnight rollover, and backfills unfinished dates whose logs still exist after downtime recovery. Historical files are checked only by size and modification time, reusing daily stats if unchanged; if delayed writes occur or historical logs were modified, that day is recalculated. If logs for an unfinished date are missing, the old report is preserved and an error is reported rather than treating missing data as zero.
Daily PV, UV, and file fingerprints for completed dates are atomically saved to `/app/data/site-stats/report.json`; failures do not advance progress, and repeated runs do not double-count, retaining the last 30 calendar days. UV is always deduplicated across the full day rather than summed across batches. Raw IPs, request parameters, and full GoAccess reports are never published in static directories. A normal run ending with `scanned 1 daily log files` indicates only one day's log was read.
Dates without log files display `–`, and dates with logs but no qualifying home page visits display `0`. The first day only includes data after access logging was enabled; zeros are not fabricated when history is unavailable.
On collection failure, the previous file is retained and the UI warns of stale data after 15 minutes; registration data source failures are independently shown as unavailable.

After updating the app JAR on the server, **upload only this collector script and the two systemd files**, without overwriting already configured `.env`, Compose, IK images, or cloud configs.
For older deployments, confirm that `application-cloud.yml` contains this template's `tomcat.accesslog` configuration under the existing `server` block (do not add a second `server` key).
If access logs already exist, no config change is needed. The app uses `/app` as its working directory; other run modes can specify the file path via `observe.site-stats.report-path`.

Run on the server under `/opt/tagent/docs/dev-ops/server`:

```bash
sudo apt-get update && sudo apt-get install -y goaccess
sudo python3 collect_site_stats.py
sudo install -m 644 tagent-site-stats.service tagent-site-stats.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now tagent-site-stats.timer
sudo systemctl start tagent-site-stats.service
sudo systemctl status tagent-site-stats.timer --no-pager
```

Uses GoAccess on the existing Linux Docker host (implemented against the Ubuntu 24.04 1.8.1 interface). The script automatically discovers the volume path mapped to `/app/data` from the running app container without hardcoding Compose volume names.
The systemd service runs as root to read this volume, with a process lock and a 280-second execution timeout; if the project path differs, update the two paths in the service file first.
Troubleshooting: `sudo journalctl -u tagent-site-stats.service -n 30 --no-pager`. After the first manual collection succeeds, refresh `/admin-stats.html`; open the home page and wait for the next collection to verify PV increments.
Regular users accessing the stats endpoint should receive 403, and unauthenticated requests should receive 401. The page's LLM time window and the site stats calendar-day range are independent of each other.

Local tests: `python -m unittest discover -s docs/dev-ops/server -p test_collect_site_stats.py`.
When no longer needed, run `sudo systemctl disable --now tagent-site-stats.timer`; do not delete the application data volume.

Back up the server database, `.env`, and mounted data volumes. After testing and packaging the new JAR on your dev machine and uploading it via SSH, run `docker compose build app` and `docker compose up -d --no-deps app` in this directory on the server, then check logs, login, and SSE. Execute database migrations separately by version; do not re-import old databases or delete data volumes when updating the app. Keep the previous image for rollback; evaluate rollback compatibility separately when database changes are involved.
