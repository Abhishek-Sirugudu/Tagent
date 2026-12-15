# Run Control, Flow Result Passing, and Diagnostics

## 1. Run Control and Terminal States

- Steering, answer-now, and cancellation are all located by `sessionId` and `runId`. The scheduling layer checks the current run first, and the execution policy then verifies the actually held context. Stale requests return a failure, and the frontend should prompt the user to refresh instead of automatically forwarding to a new Run.
- Background tasks check the current worker process and snapshot first. If the snapshot is missing or still executing, persistent history is queried by task owner. If the history is still running or awaiting confirmation, waiting continues. If there is still no basis for success after the grace period ends, a failure is recorded to avoid falsely sending a success notification to the user.
- EvalOps polling checks the evaluation status key in Redis first. When an older snapshot lacks the status key, it falls back to metadata. Upon reaching a terminal state, the full snapshot is read and re-verified; timeouts and exceptions still follow the original finalization path.

## 2. Flow Step Results

The planner provides steps and dependencies as usual. After upstream execution completes, the framework organizes results from the actual reply and tool receipts. Downstream steps decide on their own whether to use previews, query original content, or request sandbox processing.

| Source | What Downstream Steps Can Do |
| --- | --- |
| Step body | Prefer "output data"; fall back to the full reply if an older reply lacks this field. Keep the existing "result description" as the summary. |
| Saved CODE, MARKDOWN, TABLE | Use `inspect_step_output` to read chunks. Prefer `inputRefs` when the whole content needs to be processed in Python, and use `codeRef` to directly execute saved Python source code. |
| Sandbox-saved files and images | Read metadata such as filename and version. When files need processing, place them into the read-only input directory via `run_python.inputRefs`. |
| Tool evidence from this run | References are issued only after the original content has been saved and read back for verification. Prefer retaining real references adopted in the upstream reply; if unspecified, take the most recent two as supporting material. |

When the same user reads the same version of the same artifact within the same Run, they receive the same `outputId`. Changing the user, Run, artifact, or version changes this ID. `outputId` values for step bodies and temporary tool evidence remain restricted to the current attempt of the consuming step.

Each step independently maintains its accessible manifest. Execution steps can only read the direct dependencies actually listed, while final synthesis can read completed steps. Suppose A saves a document, and B reads it and mentions the ID in its reply. If C depends on both A and B, it can use the same ID. If C depends only on B, even if it can see the ID in the text, it cannot use it to read A's document.

Each step retains at most 10 saved artifacts and 2 auxiliary references. Injected previews are capped at 6,000 characters per step, with a total budget of 24,000 characters. No extra model calls are made for compression.

For example, if step 1 generates Python code and saves it successfully, and step 2 needs to run it, the model can send the following parameters in step 2, where the references come from the actual current prompt.

```json
{"codeRef":"a_example_code_ref","inputRefs":["a_example_file_ref"],"purpose":"Run the saved script and generate a chart"}
```

- `codeRef` allows only saved Python CODE and is mutually exclusive with the original `code` field. File references can be combined with `inputFiles`, up to 10 in total. Referenced artifact files must not exceed 20 MB in total. An explicit error is returned on filename conflicts or when the original version is unreadable.
- `inputRefs` provides the specified version of files in the read-only directory `/input`, exporting documents as Markdown and tables as CSV. Use the actual filenames in the directory to avoid copying the entire original content into the script. Savings from not rewriting data occur only when the model actually chooses this approach.
- If a reference is invalid, check `hint` and `availableOutputs` in the error. Candidates are filtered by purpose from the inputs already listed for the current step, returning at most 6 items for verification only. Permissions, version, and actual readability are checked at usage time. The model should verify the source and version before retrying, and state what is missing if required original content cannot be obtained. The framework will not substitute versions, re-execute code, or expand the dependency scope on its own.
- `inspect_step_output` uses `outputId`, `offset`, and `limit`, with at most 4,000 characters per page. Subsequent pages are read using the returned `nextOffset`. Tool evidence also supports `jsonPointer`. Binary files are not returned as text bodies.
- When redoing a step, only completed steps that do not need to be re-run are inherited. Temporary tool evidence from an old Run is not reused; persistent artifacts are re-read by their original version and current owner. Old snapshots with text only can still be used.
- Final synthesis does not expose business tools or the sandbox. Answer-now follows the existing tool switches, long texts allocate previews across steps, and a fallback path retains original completion results when the hard budget is exhausted.

## 3. Tool Diagnostics

Open "Run History → Load Full Trace" and expand a model request. First check the tools actually sent, then check the calls requested by the model, and finally view the tool execution records. Reasons such as sandbox disabled, connection not configured, node disabled, or phase restriction come from that specific tool selection pass. Complete configuration does not guarantee a normal remote response. Do not infer causes when historical data lacks diagnostic fields.

## 4. Run Progress

The chat page displays reasoning, body, or tool argument generation status for the current request. The streaming trace records the relative time when each type of chunk is first received, and reasoning character counts only count content returned by the provider. Repeated calls with the same step, tool, and parameters compare whether raw results are identical. This comparison is for troubleshooting only; it cannot directly determine whether reasoning is stuck in a loop and does not trigger automatic termination.

### Waiting During Tool Argument Generation

Fixed, Auto, and Flow share the same streaming timeout rules. By default, waiting for the first valid output is 300 seconds, the idle limit for normal output is 120 seconds, and tools use separate tool timeouts once execution actually begins. Browser progress updates do not extend these timeouts.

When the model has started outputting a tool call, but the next segment of arguments is delayed, the server may send only SSE comment heartbeats. Two timeouts are checked at this time, and waiting ends when either expires:

- Time since the last valid output or server heartbeat in this phase reaches `agent.streaming.idle-timeout-seconds` (default: 120 seconds).
- Time since the last real tool call chunk reaches `agent.streaming.tool-argument-timeout-seconds` (default: 300 seconds). Continuous heartbeats cannot reset this cap. Setting this property equal to the normal idle timeout disables extended waiting.

First-packet waiting, pure reasoning, and normal body text do not receive extensions from heartbeats. Earlier heartbeats are not carried over upon receiving a tool call end marker, entering tool execution, or starting the next model request. Cancellation and the Run's total budget remain in effect.

## 5. Execution, Delivery, and Review

Run History displays the number of saved artifact versions, unsaved or skipped counts, and the latest Auto review. Normal Q&A without file receipts still completes normally. Evaluation details separately display execution status, isolation checks, and rule scores. Personal artifacts are not saved during evaluation; document-type items check fields and content structure, while sandbox files check non-emptiness and whether read length matches what was declared. These checks do not prove content correctness.

### Auto Summary Reusing Delivered Artifacts

Quality inspection and summary read only server-side save receipts for the current user in the current Run. The manifest keeps the latest version per artifact ID, up to 10 items, containing ID, version, format, and title. It does not carry body text, download credentials, or storage paths. Quality inspection must verify that the deliverables requested by the user are complete and distinguish intermediate files from finished products.

When the current execution round has successfully saved a document, table, or code, and the task is completed, quality inspection passed or is deliverable, receipts are complete, and there are no save failures, Auto's summary request retains only the permission to read attachments. It delivers via the existing artifact cards and cannot call `create_artifact` again. If there are no artifacts, only sandbox files, an incomplete manifest, save failures, or unconfirmed quality inspection, the original fallback capability to submit an artifact is retained. Answer-now still follows the existing tool policy.

## Pre-Release Verification

1. In the same session, end A, start B, and then send an old intervention request targeting A. Confirm B continues executing.
2. Save a Python code artifact using Flow, then read it back in the next step and generate a file. Inspect the version references, file cards, and downloaded content in the tool trace. Redo the second step and confirm the first step is not re-run and old temporary evidence is not reused.
3. Compare requests when code execution is enabled vs. disabled on a node, confirming diagnostics match the actual tool definitions. Also test Fixed normal Q&A, Auto review, and answer-now.
4. Use a small evaluation set to verify personal files are not saved, and check that execution results and rule scores can vary independently.
5. With streaming tool calls, simulate continuous heartbeats during an argument pause, stopped heartbeats, and exceeding the argument wait cap; confirm the first continues and the latter two stop at their respective timeouts.
6. Generate a document with Auto, and verify the execution-phase save receipts, quality inspection result, and summary-phase tool list. Also test a task with only intermediate files to confirm summary can still submit a fallback document.

There is no SQL migration for this release. Switch the backend and static pages together during deployment; already-open old pages must be refreshed before using steering or answer-now.
