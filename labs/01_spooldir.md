### Spooldir Source Connector (CSV)
```sh
# 예제 데이터 다운로드
wget https://raw.githubusercontent.com/chulminkw/KafkaConnect/main/sample_data/csv-spooldir-source.csv -O ./spooldir/input/csv-spooldir-source-01.csv
```

### 1. Schema Enabled (스키마 자동추론)
```sh
# Spooldir Source 커넥터 등록
curl -X POST -H "Content-Type:application/json" http://localhost:8083/connectors --data @connector-configs/csv_spooldir_source_schema_enabled.json
# Spooldir Source 커넥터 확인
curl -X GET http://localhost:8083/connectors/csv-spooldir-source-schema-enabled/status | jq
# Spooldir Source 커넥터 삭제
curl -X DELETE http://localhost:8083/connectors/csv-spooldir-source-schema-enabled
```

### 2. Schema Disabled (명시적 스키마)
```sh
# Spooldir Source 커넥터 등록
curl -X POST -H "Content-Type:application/json" http://localhost:8083/connectors --data  @connector-configs/csv_spooldir_source_schema_disabled.json
# Spooldir Source 커넥터 확인
curl -X GET http://localhost:8083/connectors/csv-spooldir-source-schema-disabled/status | jq
# 예제 다시 다운로드
wget https://raw.githubusercontent.com/chulminkw/KafkaConnect/main/sample_data/csv-spooldir-source.csv -O ./spooldir/input/csv-spooldir-source-02.csv
# Spooldir Source 커넥터 삭제
curl -X DELETE http://localhost:8083/connectors/csv-spooldir-source-schema-disabled
```