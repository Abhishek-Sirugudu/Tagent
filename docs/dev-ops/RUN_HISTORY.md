# Run History, Replay, and Notifications

`/history.html` displays only the logged-in user's own runs. V067 adds `ai_run_history`, storing the question, the server-bound Agent configuration version for that run, policy, status, final answer, and capped diagnostic events. It is independent of Redis reconnect events and the TTL of tool evidence.

- The execution entry point inserts a unique `runId` before starting routing and external calls; Redis expiration will not cause the same `runId` to be executed again.
- The Agent version is bound within the execution lease. Editing drafts does not alter an already enabled version.
- The final answer comes from the user-visible body written to conversation memory; diagnostic tokens are never masqueraded as the final answer.
- Diagnostics store up to 2,000 entries and about 1 MiB of character content; overly long individual entries leave a truncated preview marked as truncated. The final answer is stored separately. Raw tool content still uses the existing tool evidence service governed by ownership and TTL.
- Active processes renew heartbeats every 30 seconds. `RUNNING` records without a heartbeat for 3 minutes are shown as `INTERRUPTED` and will not automatically replay operations that may have external side effects. Waiting for plan confirmation is shown separately as `BLOCKED`.
- During temporary database outages, diagnostic writes for active executions may be incomplete; the page will not claim to have saved the full HTTP stream or a success result that did not actually occur.
- `/outcomes.html?runId=...` can create standalone artifacts and feedback from that run. Copying for reuse is an explicit operation and will not automatically inject all historical artifacts into new task contexts.

### Auto-Generating Document, Table, and Code Files

The model saves artifacts through the same `create_artifact` tool. `MARKDOWN` uses `content.markdown` and downloads as `.md`; `TABLE` uses `content.columns` and `content.rows` and downloads as `.csv`; `CODE` uses `content.filename`, `content.language`, and `content.code` and downloads a single source file under its original filename. Source code preserves indentation and line breaks, previews as plain text on the page, is not executed, and does not indicate compilation or runtime verification. Multi-file ZIP archives are not currently generated.

Example prompt: Please generate a Python script that reads a CSV and summarizes amounts by category, save it as `summary.py` using `create_artifact` for easy download, and explain how to use it.

During generation, the stage displays "Generating artifact content"; if parameters are invalid, feedback provides the JSON location, field requirements, and format example, and attempts one repair. If repair still fails, the artifact tool is withdrawn for this model call so the model provides the content directly and clearly states that the file was not saved, avoiding endlessly rewriting the entire file. Once saved successfully, an artifact card is displayed; the download URL appears only after backend persistence succeeds. Recovery states are isolated across different runs and nodes, and regular business tools are not disabled because of this.

This reuses the V069 artifact and version tables and requires no new migration. Code file downloads use attachment responses; filenames allow only a single filename without directories or path traversal. Historical version, owner user, and task checks remain in effect.

New history begins recording after the upgrade; old conversations continue to be viewed via the original session list without fabricating configuration versions or diagnostic events for old runs.

## Session and Evaluation History

Both normal sessions and EvalOps sessions verify ownership by the currently logged-in user. When an old session lacks registration, consistent ownership is verified from MySQL messages and persistent run history rather than allowing access by session name prefix; administrators cannot use this to read other users' sessions either.

`GET /api/v1/history/session/{sessionId}?offset=0&limit=50` returns the user's own run summaries, defaulting to 50 items per page and at most 100 items. Even if a task fails or is canceled before writing chat messages, existing status and diagnostics can still be read from persistent history. Detailed events are loaded upon expansion, and old plans and approvals are read-only. Missing snapshots, expired Redis entries, or page refreshes should not restore finished steps back to running; unsaved information is never disguised as a complete record.

FLOW dependency labels and step bodies use the same rules across real-time execution, continuation after plan confirmation, and historical replay. Replay deduplicates by account, session, run, and event identity; new calls to a same-named tool are still shown separately. Late tokens can supplement the body text without reverting a terminal state back to running.

## Preparation Progress and Run Context

SSE can display stages for selecting Agent, preparing Agent, connecting MCP, as well as Advisor memory retrieval, RAG routing, retrieval, and reranking. Long waits show elapsed wait time without predicting completion percentages and without treating heartbeats as model response activity. These transient progress indicators are not written to the final answer or persistent diagnostics.

After thread switching, Advisor continues propagating trusted user, run, and model purpose information, and auxiliary calls are billed to the same run ledger. Cancellation and thread reuse will never inherit another user's context.

## Inbox

When a normal task finishes or fails overall, a deduplicated notification is sent to the owner; the corresponding task currently visible can be automatically marked as read, while other tasks or background tabs remain unread. Clicking a notification navigates to the corresponding run, falling back to persistent history if the snapshot has expired.

"Mark all as read" modifies only the read flags of the user's own notifications without confirming plans, answering questions, or approving tools. The request processes retained notifications up to a timestamp cutoff and skips records added or updated during that period. Notifications continue to use polling and do not include system push or email.
