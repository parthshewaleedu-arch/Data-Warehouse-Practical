#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
EVIDENCE_DIR="$ROOT_DIR/evidence/part_c"
PYTHON_BIN="$ROOT_DIR/.venv/bin/python"

mkdir -p "$EVIDENCE_DIR"
cd "$SCRIPT_DIR"

echo "=== [C1] Building & Starting 5 Real-Time Containers ==="
docker compose up -d --build --wait

echo "=== [C1] Verifying running containers and creating Kafka topic 'grocery-events' ==="
{
  docker compose ps
  docker exec kafka kafka-topics --create --if-not-exists \
    --bootstrap-server localhost:9092 \
    --topic grocery-events \
    --partitions 1 \
    --replication-factor 1
  docker exec kafka kafka-topics --describe --bootstrap-server localhost:9092 --topic grocery-events
} | tee "$EVIDENCE_DIR/c1_containers_and_topic.txt"

echo "=== [C2] Creating orders_stream in ClickHouse ==="
docker exec -i clickhouse clickhouse-client --multiquery < clickhouse/01_create_orders_stream.sql | tee "$EVIDENCE_DIR/c2_clickhouse_schema.txt"

echo "=== [C3] Starting Spark Structured Streaming job before Producer ==="
# Stop any previous streaming job inside container if re-running
docker exec spark pkill -f "[s]tream_to_clickhouse.py" >/dev/null 2>&1 || true
docker exec spark rm -rf /tmp/freshcart_spark_checkpoint /tmp/spark_streaming.log >/dev/null 2>&1 || true

docker exec -d spark bash -c "/opt/spark/bin/spark-submit \
  --master 'local[2]' \
  --conf 'spark.driver.memory=512m' \
  --conf 'spark.jars.ivy=/home/spark/.ivy2' \
  --packages org.apache.spark:spark-sql-kafka-0-10_2.12:3.5.3 \
  /opt/spark-app/stream_to_clickhouse.py > /tmp/spark_streaming.log 2>&1"

echo "Waiting for Spark Streaming to initialize and subscribe to Kafka..."
for i in $(seq 1 45); do
  if docker exec spark grep -q "Subscribing to Kafka" /tmp/spark_streaming.log 2>/dev/null; then
    echo "Spark Streaming subscribed and ready (${i}s)."
    break
  fi
  sleep 1
done
sleep 5

echo "=== [C4] Starting Python Kafka Producer (1 event/sec) ==="
"$PYTHON_BIN" producer/producer.py > "$EVIDENCE_DIR/c4_producer_output.log" 2>&1 &
PRODUCER_PID=$!
echo "Producer started with PID=$PRODUCER_PID"

echo "=== [C5] Querying ClickHouse 3 times (15-20 seconds apart) ==="
: > "$EVIDENCE_DIR/c5_monitoring_counts.txt"
for obs in 1 2 3; do
  sleep 16
  {
    echo "--- Observation $obs ($(date -u '+%Y-%m-%d %H:%M:%S UTC')) ---"
    docker exec -i clickhouse clickhouse-client --multiquery --format=PrettyCompactMonoBlock < clickhouse/02_monitoring_queries.sql
  } | tee -a "$EVIDENCE_DIR/c5_monitoring_counts.txt"
done

echo "=== [C7] Snapshot Comparison Test (Pause Producer -> Copy to orders_batch -> Resume Producer) ==="
{
  echo "--- Step 1: Pause Producer (PID=$PRODUCER_PID) & wait 6s for pending events ---"
  kill "$PRODUCER_PID" 2>/dev/null || true
  wait "$PRODUCER_PID" 2>/dev/null || true
  sleep 6

  echo "--- Step 2: Create orders_batch and copy orders_stream once (equal counts initially) ---"
  docker exec -i clickhouse clickhouse-client --multiquery --format=PrettyCompactMonoBlock < clickhouse/03_snapshot_comparison_c7.sql

  echo "--- Step 3: Resume Producer for 12s without updating orders_batch ---"
  "$PYTHON_BIN" producer/producer.py >> "$EVIDENCE_DIR/c4_producer_output.log" 2>&1 &
  PRODUCER_PID=$!
  sleep 12

  echo "--- Step 4: Verify orders_stream grew while orders_batch remained unchanged ---"
  docker exec -i clickhouse clickhouse-client --format=PrettyCompactMonoBlock --query "
    SELECT 'orders_stream' AS table_name, count() AS row_count, round(sum(amount), 2) AS total_amount FROM freshcart_realtime.orders_stream
    UNION ALL
    SELECT 'orders_batch' AS table_name, count() AS row_count, round(sum(amount), 2) AS total_amount FROM freshcart_realtime.orders_batch
  "
} | tee "$EVIDENCE_DIR/c7_snapshot_comparison.txt"

docker cp spark:/tmp/spark_streaming.log "$EVIDENCE_DIR/c3_spark_streaming.log"

echo "=== Part C script leaving Spark + Producer running for Grafana verification (Producer PID=$PRODUCER_PID) ==="
echo "$PRODUCER_PID" > "$EVIDENCE_DIR/producer.pid"
