#!/usr/bin/env python3
"""
Part C3: Spark Structured Streaming -> ClickHouse (orders_stream)
Subscribes to Kafka topic 'grocery-events', parses the four JSON fields
(city, product_category, amount, event_time), converts event_time to TimestampType,
and inserts micro-batches into ClickHouse using foreachBatch and clickhouse-connect.
"""

import os
import clickhouse_connect
from pyspark.sql import SparkSession
from pyspark.sql.functions import col, from_json, to_timestamp
from pyspark.sql.types import DoubleType, StringType, StructField, StructType


KAFKA_BOOTSTRAP = os.environ.get("KAFKA_INTERNAL_BOOTSTRAP", "kafka:29092")
KAFKA_TOPIC = os.environ.get("KAFKA_TOPIC", "grocery-events")
CH_HOST = os.environ.get("CLICKHOUSE_HOST", "clickhouse")
CH_PORT = int(os.environ.get("CLICKHOUSE_HTTP_PORT", "8123"))
CH_DB = os.environ.get("CLICKHOUSE_DB", "freshcart_realtime")
CH_USER = os.environ.get("CLICKHOUSE_USER", "default")
CH_PASS = os.environ.get("CLICKHOUSE_PASSWORD", "")
CHECKPOINT_DIR = os.environ.get("SPARK_CHECKPOINT_DIR", "/tmp/freshcart_spark_checkpoint")


EVENT_SCHEMA = StructType(
    [
        StructField("city", StringType(), True),
        StructField("product_category", StringType(), True),
        StructField("amount", DoubleType(), True),
        StructField("event_time", StringType(), True),
    ]
)


def write_batch_to_clickhouse(batch_df, batch_id):
    rows = batch_df.collect()
    if not rows:
        return

    data = [
        (r["city"], r["product_category"], float(r["amount"]), r["event_time"])
        for r in rows
        if r["city"] is not None and r["event_time"] is not None
    ]

    if not data:
        return

    client = clickhouse_connect.get_client(
        host=CH_HOST,
        port=CH_PORT,
        username=CH_USER,
        password=CH_PASS,
        database=CH_DB,
    )
    try:
        client.insert(
            "orders_stream",
            data,
            column_names=["city", "product_category", "amount", "event_time"],
        )
        print(
            f"[SPARK][batch={batch_id}] Inserted {len(data)} rows into {CH_DB}.orders_stream",
            flush=True,
        )
    finally:
        client.close()


def main():
    spark = (
        SparkSession.builder.appName("FreshCartRealTimeStreaming")
        .config("spark.sql.session.timeZone", "UTC")
        .getOrCreate()
    )
    spark.sparkContext.setLogLevel("WARN")

    print(
        f"[SPARK] Subscribing to Kafka={KAFKA_BOOTSTRAP}, topic='{KAFKA_TOPIC}' -> ClickHouse={CH_HOST}:{CH_PORT}/{CH_DB}.orders_stream",
        flush=True,
    )

    raw_df = (
        spark.readStream.format("kafka")
        .option("kafka.bootstrap.servers", KAFKA_BOOTSTRAP)
        .option("subscribe", KAFKA_TOPIC)
        .option("startingOffsets", "latest")
        .option("failOnDataLoss", "false")
        .load()
    )

    parsed_df = (
        raw_df.selectExpr("CAST(value AS STRING) AS json_str")
        .select(from_json(col("json_str"), EVENT_SCHEMA).alias("data"))
        .select("data.*")
        .withColumn("event_time", to_timestamp(col("event_time"), "yyyy-MM-dd HH:mm:ss"))
        .filter(col("event_time").isNotNull())
    )

    query = (
        parsed_df.writeStream.outputMode("append")
        .foreachBatch(write_batch_to_clickhouse)
        .option("checkpointLocation", CHECKPOINT_DIR)
        .trigger(processingTime="2 seconds")
        .start()
    )

    query.awaitTermination()


if __name__ == "__main__":
    main()
