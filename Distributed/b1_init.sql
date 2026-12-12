-- B1: Enable Citus extension on coordinator and register both worker nodes
CREATE EXTENSION IF NOT EXISTS citus;

-- Register worker nodes idempotently
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker1' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker1', 5432);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker2' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker2', 5432);
    END IF;
END $$;

-- Verify active worker nodes
SELECT * FROM citus_get_active_worker_nodes();
