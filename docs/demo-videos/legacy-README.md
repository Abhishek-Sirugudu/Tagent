# Legacy Screen Recording Guide (Not Current Demos)

This page is an archive of early screen recordings and script usage. Please see the [Current Re-recorded Collection](README.md) and do not interpret the new clips using the old numbering.

# TAgent Feature Demo Screen Recordings

These recordings are split and saved by feature so that only changed clips need to be replaced later. The recording script is located at `scripts/record-demo-videos.cjs`.

## Recording List

| No. | Feature | File |
| --- | --- | --- |
| 01 | Basic Q&A with Fixed / Auto / Flow strategies | `01-three-strategies-basic-qa.mp4` |
| 02 | Auto-routing Agent selection | `02-auto-route-agent-selection.mp4` |
| 03 | Runtime dynamic tool attachment via `request_tool` | `03-runtime-dynamic-tool-attachment.webm` |
| 04 | Proactive clarification via `ask_user` for missing user info | `04-proactive-clarification.webm` |
| 05 | Flow plan confirmation, editing, and execution | `05-flow-plan-confirm-edit.webm` |
| 06 | Auto-mode steering and answer-now | `06-auto-steer-answer-now.mp4` |
| 07 | Memory and RAG grounding display | `07-memory-and-rag-grounding.mp4` |
| 08 | Human approval for high-risk tools (approve execution) | `08-high-risk-tool-approval.mp4` |
| 09 | Run-ID step-level redo | `09-run-id-step-redo.mp4` |
| 10 | Token consumption and MCP observability page | `10-token-usage-and-mcp-observability.webm` |
| 11 | Long-term memory management page | `11-long-term-memory-management.mp4` |
| 12 | SSE disconnect/reconnect and background continuation | `12-reconnect-background-continuation.mp4` |
| 13 | Image URL, upload, and multimodal understanding | `13-image-understanding.mp4` |
| 14 | Scheduled tasks and object watcher | `14-scheduled-tasks-and-object-watcher.mp4` |
| 15 | Interactive notification inbox, current-session hiding, and cross-session alerts | `15-inbox-feature-demo.mp4` |

## Re-recording

Make sure `ai-agent-station-study` is running locally and accessible at `http://localhost:8099`. Before the first recording, install dependencies:

```bash
npm install --prefix docs/demo-videos
```

Then run:

```bash
node docs/demo-videos/scripts/record-demo-videos.cjs
```

To re-record only a single clip:

```bash
node docs/demo-videos/scripts/record-demo-videos.cjs --only=05
```

By default, it logs in using `admin / 123456`, which can be overridden via environment variables:

```bash
TAGENT_DEMO_URL=http://localhost:8099 TAGENT_DEMO_USER=admin TAGENT_DEMO_PASSWORD=123456 node docs/demo-videos/scripts/record-demo-videos.cjs
```

Recording defaults to `1280x720` and can be overridden with `TAGENT_DEMO_WIDTH` / `TAGENT_DEMO_HEIGHT`. Explanatory overlays are disabled by default; set `TAGENT_DEMO_OVERLAY=1` to enable them. The script natively outputs WebM; clips 01, 02, 06, 07, 08, and 09 are currently manually reviewed MP4 finals.

Clip 09 depends on a non-expired historical run snapshot. When re-recording, you must explicitly provide the source session and command so the script does not mistakenly use the author's local historical data:

```bash
TAGENT_DEMO_REDO_SESSION_ID=session_xxx TAGENT_DEMO_REDO_COMMAND="/runId-stepN revision requirement" node docs/demo-videos/scripts/record-demo-videos.cjs --only=09
```
