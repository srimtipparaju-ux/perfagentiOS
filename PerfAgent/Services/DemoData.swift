//
//  DemoData.swift
//  PerfAgent — OpsMind iOS
//
//  Demo mode: works fully offline, no API key required.
//  Sample log mirrors the perf-demo seeded incident scenario.
//

import Foundation

enum DemoData {

    static let sampleLog = """
    2026-06-10T09:14:02Z [postgres] LOG: duration: 8423.5 ms statement: SELECT o.*, c.name FROM orders o JOIN customers c ON o.customer_id = c.id WHERE o.created_at > now() - interval '90 days' ORDER BY o.total DESC
    2026-06-10T09:14:05Z [postgres] WARNING: seq scan on orders (4.2M rows), no index on created_at
    2026-06-10T09:14:11Z [pgbouncer] ERROR: no more connections allowed (max_client_conn=100), 37 clients waiting
    2026-06-10T09:14:13Z [app] ERROR: PoolTimeoutError: could not acquire connection within 5000ms (service=checkout-api)
    2026-06-10T09:14:20Z [postgres] LOG: process 41123 still waiting for ShareLock on transaction 99812 after 1000.041 ms — blocked by process 40887 (UPDATE inventory SET qty = qty - 1)
    2026-06-10T09:14:31Z [k8s] Warning: Pod checkout-api-7d9f4 OOMKilled (memory limit 512Mi exceeded, usage 547Mi)
    2026-06-10T09:14:33Z [k8s] Normal: Pod checkout-api-7d9f4 restarted (restart count: 4 in last 10m, CrashLoopBackOff imminent)
    2026-06-10T09:14:40Z [node-exporter] disk io_wait 38% on /dev/nvme1 (pg_wal volume), write latency p99 84ms
    2026-06-10T09:14:52Z [postgres] LOG: checkpoint complete: wrote 18234 buffers (44.5%); sync time 9.21s
    2026-06-10T09:15:01Z [replica-1] WARNING: replication lag 47s behind primary (wal_receiver streaming)
    2026-06-10T09:15:09Z [app] ERROR: 502 Bad Gateway spike: 142 requests failed in last 60s (upstream checkout-api)
    2026-06-10T09:15:15Z [pgbouncer] ERROR: server connection crashed, pool checkout reset
    """

    static let sampleResult = AnalysisResult(
        summary: "The checkout path is in a cascading failure: an unindexed 90-day orders query is saturating the database, exhausting the connection pool, and starving the checkout-api pods, which are simultaneously being OOMKilled in Kubernetes. Replication lag and WAL disk pressure indicate the incident is spreading to the storage and replica tiers.",
        healthScore: 34,
        findings: [
            Finding(
                skill: "slow-query",
                severity: .critical,
                title: "8.4s sequential scan on orders table",
                evidence: "duration: 8423.5 ms ... seq scan on orders (4.2M rows), no index on created_at",
                recommendation: "Create a composite index: CREATE INDEX CONCURRENTLY idx_orders_created_total ON orders (created_at DESC, total DESC). Re-run EXPLAIN ANALYZE to confirm index scan."
            ),
            Finding(
                skill: "connection-pool",
                severity: .critical,
                title: "PgBouncer pool exhausted — 37 clients queued",
                evidence: "no more connections allowed (max_client_conn=100), 37 clients waiting; PoolTimeoutError in checkout-api",
                recommendation: "Raise max_client_conn temporarily and enable transaction pooling mode. Long-term: fix the slow query holding connections open and add statement_timeout=10s."
            ),
            Finding(
                skill: "kubernetes",
                severity: .high,
                title: "checkout-api OOMKilled, approaching CrashLoopBackOff",
                evidence: "OOMKilled (memory limit 512Mi exceeded, usage 547Mi), restart count: 4 in last 10m",
                recommendation: "Raise the memory limit to 768Mi as an immediate mitigation, then profile the service — connection retry storms during pool exhaustion often balloon memory. Add a PodDisruptionBudget."
            ),
            Finding(
                skill: "lock-contention",
                severity: .high,
                title: "ShareLock wait >1s on inventory UPDATE",
                evidence: "process 41123 still waiting for ShareLock on transaction 99812 after 1000.041 ms",
                recommendation: "Identify the blocking transaction with pg_blocking_pids(). Shorten the inventory UPDATE transaction and consider SELECT ... FOR UPDATE SKIP LOCKED for queue-style access."
            ),
            Finding(
                skill: "disk-io",
                severity: .medium,
                title: "WAL volume io_wait at 38%, checkpoint sync 9.2s",
                evidence: "io_wait 38% on /dev/nvme1 (pg_wal volume); checkpoint sync time 9.21s",
                recommendation: "Spread checkpoints: raise checkpoint_completion_target to 0.9 and max_wal_size. Verify the WAL volume has provisioned IOPS headroom."
            ),
            Finding(
                skill: "replication-lag",
                severity: .medium,
                title: "Replica 47s behind primary",
                evidence: "replication lag 47s behind primary (wal_receiver streaming)",
                recommendation: "Lag is downstream of WAL disk pressure — resolve disk-io first. Route read traffic away from replica-1 until lag drops below 5s."
            ),
            Finding(
                skill: "app-errors",
                severity: .medium,
                title: "502 spike: 142 failed requests/min",
                evidence: "502 Bad Gateway spike: 142 requests failed in last 60s (upstream checkout-api)",
                recommendation: "Symptom of pod restarts + pool exhaustion. Add circuit breaker with exponential backoff at the gateway so retries don't amplify load."
            )
        ],
        detectedSkills: [
            "slow-query", "connection-pool", "kubernetes",
            "lock-contention", "disk-io", "replication-lag", "app-errors"
        ]
    )
}
