FROM apache/spark:3.5.3-python3

USER root
RUN pip3 install --no-cache-dir "clickhouse-connect==0.7.19"
RUN mkdir -p /home/spark/.ivy2 /tmp/freshcart_spark_checkpoint && \
    chmod -R 777 /home/spark/.ivy2 /tmp/freshcart_spark_checkpoint

ENV HOME=/home/spark
WORKDIR /opt/spark-app
