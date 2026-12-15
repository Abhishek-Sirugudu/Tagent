# Parallel Search MCP (Optional)

Integrates [Parallel Search MCP](https://docs.parallel.ai/integrations/mcp/search-mcp) through TAgent's existing `streamable-http` assembly path to provide `web_search` and `web_fetch`. `https://search.parallel.ai/mcp` supports free anonymous access without a Parallel API Key; the free tier is rate-limited and suitable for exploration and lightweight usage. This only provides an optional configuration and does not replace existing search services.

## Manual Admin Configuration and Binding

The following SQL is intended for a v1.28.0 development database that has already completed V062 and V063, allowing an admin to add a private connection to their own original model and Agent. For migration ordering, see [Workspace Guide](../USER_AGENT_WORKSPACE.md#local-and-production-migration-order). Do not run this directly on a production database, and do not use these SQL statements to modify model copies generated in personal workspaces.

In the same SQL session, fill in the actual admin's `admin_user.user_id` (not the username) and model ID, and run the read-only verification first:

```sql
SET @parallel_owner = '<actual admin user_id>';
SET @parallel_model = '<original model ID of that admin>';
SET @parallel_mcp = 'parallel-search';

-- Must return one row: the admin is enabled, and the model is enabled and owned by that admin.
SELECT u.user_id, m.model_id
FROM admin_user u
JOIN ai_client_model m ON m.owner_user_id = u.user_id
WHERE u.user_id = @parallel_owner AND u.role = 'ADMIN' AND u.status = 1
  AND m.model_id = @parallel_model AND m.status = 1 AND m.source_model_id IS NULL;

-- Both queries below must return empty; otherwise switch to an unused MCP ID and re-verify.
SELECT mcp_id FROM ai_client_tool_mcp WHERE mcp_id = @parallel_mcp;
SELECT id FROM ai_client_config
WHERE source_type = 'model' AND source_id = @parallel_model
  AND target_type = 'tool_mcp' AND target_id = @parallel_mcp;
```

Proceed only after verification matches expectations. The target Agent and Client must also belong to the same admin; model bindings affect all Clients directly using that model, so create a separate admin model first if isolation is needed. Pause related runs before inserting, and execute `ROLLBACK` if any step fails without committing:

```sql
START TRANSACTION;
INSERT INTO ai_client_tool_mcp
    (mcp_id, mcp_name, transport_type, transport_config, request_timeout, status,
     owner_user_id, is_public, create_time, update_time)
VALUES
    (@parallel_mcp, 'parallel-search', 'streamable-http',
     '{"url":"https://search.parallel.ai/mcp","headers":{"User-Agent":"TAgent/parallel-search-example"}}',
     180, 1, @parallel_owner, 0, NOW(), NOW());

INSERT INTO ai_client_config
    (source_type, source_id, target_type, target_id, ext_param, status, create_time, update_time)
VALUES
    ('model', @parallel_model, 'tool_mcp', @parallel_mcp, '""', 1, NOW(), NOW());
COMMIT;
```

`owner_user_id` is required: omitting it defaults to the inaccessible `__legacy_unowned__`, which even admins cannot invoke. `is_public=0` keeps the connection private to the admin and does not distribute it to regular users. Do not modify or delete existing bindings, and do not insert duplicates. After restarting the application and re-assembling the target Agent, admins can inspect the relationship in `agent-config.html`.

The transport configuration matches [`transport.json`](transport.json) in this directory without adding authentication headers. The timeout `180` is read in seconds. This configuration uses the admin maintenance path and does not require opening the personal MCP domain allowlist.

You can try this prompt in the chat page: "Search for Spring AI MCP client documentation and return source links; read https://docs.parallel.ai/integrations/mcp/search-mcp and summarize the anonymous integration method." Whether the model invokes the tools depends on the model and Agent configuration. It is recommended to reuse a stable `session_id` across search and fetch calls in the same session; do not fabricate `model_name`.

## Regular User Workspaces and Optional Public Tool Pool

- **Personal Connection**: First, the admin adds the exact domain `search.parallel.ai` to `agent.workspace.mcp-allowed-hosts` while keeping existing trusted domains. Users add a Streamable HTTP connection under "My MCP" on `/user-agents.html` with URL `https://search.parallel.ai/mcp` and an empty token, then select the connection on the execution node and save. The workspace generates user-owned connections and node authorizations; you cannot replace this flow by inserting SQL bindings onto platform source models, and `agent-config.html` is not open to regular users.
- **Public Tool Pool (Optional Admin Choice)**: Not shared by default in this example. Once an admin confirms willingness to expose the service and its quota to users, they can set `is_public` on that source connection to `1`. Users receive their own copy of the platform connection upon login or session refresh; existing personal nodes must enable the public tool pool and re-save to include the new connection. Platform-managed connections do not require users to configure the personal domain allowlist, and copies do not automatically sync subsequent source config changes. See full boundaries in [Public Tool Catalog Guide](../USER_AGENT_WORKSPACE.md#public-tool-catalog-and-retrieval-fix-v063).

## Reproducible MCP Smoke Test

Install Java 17 and Maven, then run from the repository root (dependencies are declared in the project POM):

```bash
# Local HTTP fixture: verifies actual assembly, discovery, tool execution, and request headers without calling external services
mvn -pl ai-agent-station-study-app -am -Dtest=ParallelSearchMcpTest -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false test

# Live anonymous endpoint: the same loader reads transport.json, searches, and fetches a web page
mvn -pl ai-agent-station-study-app -am -Dtest=ParallelSearchMcpTest -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false -Dparallel.search.live=true test
```

The test uses a mock DAO in place of the database, parses configuration via `AgentRepository.queryAiClientToolMcpVOByMcpId`, and creates the client via `AiClientToolMcpNode.createMcpSyncClient`. No MySQL, Redis, application, or LLM needs to be running. The live test executes MCP tools directly and asserts that the result contains source URLs and non-empty excerpts; it does not verify the LLM Agent reasoning loop or full runtime ownership checks. Default tests do not access the external network. The live test consumes free-tier quota and will fail under rate limits or service unavailability; do not retry repeatedly in an automated loop.
