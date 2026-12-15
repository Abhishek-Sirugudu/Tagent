# Knowledge Base Ingestion and Maintenance

This guide corresponds to `knowledge.html` and `V066__knowledge_ingestion.sql` in v2.0.0. Existing deployments must verify migration status before enabling the new version; see the [v2 Upgrade Guide](V2_UPGRADE.md) for the upgrade sequence.

## Data and Visibility

- `ai_rag_ingestion_task` stores task ownership, stage, progress, attempt count, error summary, and worker lease; account identity is taken from the login session.
- Original files are stored in the application's private data directory, defaulting to `./data/rag-ingestion`. Paths use only a generated UUID rather than the uploaded filename; APIs never return the original file path, checksum, or worker lease.
- File content is deduplicated by SHA-256 within the scope of "user + knowledge base tag"; retries under the same user and tag reuse stable file and chunk identifiers.
- After all indexing completes, the file catalog entry is registered and the task is then marked as succeeded. The unified recall gate reads the MySQL publication status; chunks from processing, failed, canceled, or deleting tasks will not appear in vector or keyword search results.
- Legacy materials without task records remain available based on their enabled catalog entry, user, tag, and file source. New chunks must also match the full file identifier. Retrieval fails rather than skipping checks if publication metadata is unavailable.
- This is not a distributed transaction across PostgreSQL, Elasticsearch, and MySQL: invisible partial writes may temporarily exist in storage. An explicit retry cleans up the failed scope first, and a failed deletion preserves the task or catalog entry for subsequent cleanup.

## Usage Workflow

1. Open **My Knowledge Base**, select a tag, and choose a file. `202 Accepted` indicates the original file has been saved and queued, not that ingestion has completed.
2. The page refreshes active tasks every 5 seconds, displaying validation, parsing, context generation, vector indexing, keyword indexing, and catalog publishing stages.
3. Failures retain the original file and show a user-understandable reason. **Retry Ingestion** first validates the original file, cleans up previous partial writes, and then re-executes; this will incur corresponding model usage again.
4. **View Chunks** reads stored text by file ownership, up to 10 chunks per page and 6,000 characters per chunk, without calling any model. Previews during processing may show unpublished chunks belonging to the current user.
5. **Retrieval Test** queries only the current user's enabled knowledge bases and shows the status and recalled chunks of both retrieval branches. It uses the embedding model and does not generate a chat response.
6. Deleting an active task first requests cancellation. Once the worker thread has actually exited, the page shows awaiting cleanup; clicking delete again cleans up the indexes, catalog entry, and original file. Concurrent cleanup will not run on a task that is still writing.

The legacy chat upload endpoint still waits for ingestion to actually finish before returning success; on wait timeout, it prompts the user to check the task on the knowledge base page instead of treating queueing as success.

## Configuration and Pre-Deployment Checks

```yaml
agent:
  rag:
    ingestion-dir: /app/data/rag-ingestion
    max-upload-bytes: 20971520
    vector-table: vector_store
    retrieval-timeout-ms: 5000
    retrieval-workers: 4
    retrieval-queue-capacity: 64
```

- The vector table name is resolved in the order `agent.rag.vector-table` → `spring.ai.vectorstore.pgvector.table-name` → `vector_store`, maintaining compatibility with the original Spring AI default table. Ingestion, retrieval, preview, and deletion use the same table name; it must point to the existing RAG vector table and must not create a new table merely from defaults. Environments that previously explicitly used `vector_store_openai` should keep that table name configuration.
- The original files directory must reside on a persistent private application data volume and must not be configured inside a static web directory. Backups should include MySQL metadata, this directory, and existing vector/keyword data together.
- Execute V066 before starting the application with this feature; if the migration is missing, the ingestion queue logs an error and stops accepting successful results, and the retrieval publication gate also rejects unverified data.
- Currently, the task worker pool has only 1 worker thread per application process, and the queue is persisted in the database. This is verified for existing single-application deployments; multi-replica deployments must share the original files volume and verify lease, network partition, and storage write isolation before enabling.
- Currently, only single-file size is limited; there are no per-user quotas for cumulative storage, file count, or queued tasks yet. Before opening uploads, monitor private data volume capacity and rate-limit ingress traffic according to deployment scale.
- After an abnormal process exit, expired tasks transition to failed while original files are retained; model quota will not be consumed again automatically. The user confirms whether to retry or delete.
- Platform embedding/auxiliary model authorization is jointly verified by personal model policies and actual model HTTP requests. Disabling authorization will not silently fall back to another user's key.

## Offline Verification Entry Points

- `RagIngestionLifecycleTest`: Tests H2 task status with V066, ownership, deduplication, retry cleanup, cancel/delete order, source file safety, and publication visibility.
- `KnowledgeAccessTest`: Tests knowledge base API authentication, owner filtering, auxiliary model policy, retrieval degradation/failure, and preview scope.
- `RagStorageContractTest`: Tests ES bulk single-item failure, deletion response completeness, exact matching for legacy filenames, and the keyword publication gate.
- `src/test/frontend/knowledge-ui.integration.cjs`: Local static page + mock API; covers upload queueing, task actions, pagination, CSRF, text escaping, degradation notices, and mobile layout.

These tests do not call real models and do not read from or write to production servers or original databases.
