-- B3: Inspect shards and worker placement for orders_distributed
SELECT
    shardid,
    shard_name,
    nodename,
    nodeport,
    shard_size
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
ORDER BY shardid;

-- Count shard placements per worker
SELECT
    nodename,
    nodeport,
    COUNT(*) AS shard_count
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
GROUP BY nodename, nodeport
ORDER BY nodename;
