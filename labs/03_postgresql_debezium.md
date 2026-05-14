### PostgreSQL Debezium CDC Source Connector

#### 1. PostgreSQL 사전 준비
`public.users` 테이블은 컨테이너 기동 시 `initdb/01_create_users.sql` 로 자동 생성된다.

```sh
# PostgreSQL 컨테이너 접속
docker exec -it postgres psql -U postgres -d testdb

# WAL 레벨 확인 (logical 이어야 함)
SHOW wal_level;

# 테이블 / 스키마 확인
\d public.users

# 초기 데이터 입력 (스냅샷 검증용)
INSERT INTO public.users (id, first_name, last_name, email, gender, ip_address, last_login, account_balance, country, favorite_color) VALUES
  (1, 'Alice', 'Kim',  'alice@example.com', 'F', '10.0.0.1', NOW(), 1000.50, 'KR', 'red'),
  (2, 'Bob',   'Lee',  'bob@example.com',   'M', '10.0.0.2', NOW(),  250.00, 'US', 'blue');

# 종료
\q
```

#### 2. Debezium Source 커넥터 등록
```sh
# 커넥터 등록
curl -X POST -H "Content-Type:application/json" http://localhost:8083/connectors --data @connector-configs/postgres_debezium.json
# 커넥터 상태 확인
curl -X GET http://localhost:8083/connectors/postgres-cdc-users-source/status | jq
# 생성된 토픽 확인 (topic.prefix.schema.table → postgres.public.users)
docker exec -it broker kafka-topics.sh --bootstrap-server broker:9092 --list | grep postgres
```

#### 3. 초기 스냅샷 메시지 확인
```sh
# 콘솔 컨슈머로 메시지 확인
docker exec -it broker kafka-console-consumer.sh \
  --bootstrap-server broker:9092 \
  --topic postgres.public.users \
  --from-beginning
```

#### 4. CDC 동작 테스트 (INSERT / UPDATE / DELETE)
```sh
# PostgreSQL 재접속
docker exec -it postgres psql -U postgres -d testdb
```
```sql
-- INSERT
INSERT INTO public.users (id, first_name, last_name, email, gender, ip_address, last_login, account_balance, country, favorite_color)
VALUES (3, 'Charlie', 'Park', 'charlie@example.com', 'M', '10.0.0.3', NOW(), 500.00, 'KR', 'green');

-- UPDATE
UPDATE public.users SET email = 'alice@new.com', account_balance = 1200.00 WHERE id = 1;

-- DELETE
DELETE FROM public.users WHERE id = 2;
```

#### 5. Elasticsearch Index Template 미리 등록
Debezium 이 `TIMESTAMPTZ` 를 마이크로초 정밀도 ISO 문자열(`.704724Z`)로 보내는데, ES dynamic mapping 은 밀리초까지만 `date` 로 인식하고 그 외에는 `text` 로 폴백한다. 그러면 Kibana 가 시간 필드로 못 쓰므로, **Sink 커넥터를 등록하기 전에** template 으로 매핑을 강제한다.

```sh
# postgres.* 패턴 인덱스에 자동 적용될 매핑 template 등록
curl -X PUT "http://localhost:9200/_index_template/postgres_template" \
  -H "Content-Type: application/json" -d '{
    "index_patterns": ["postgres.*"],
    "template": {
      "mappings": {
        "properties": {
          "last_login": {
            "type": "date",
            "format": "strict_date_optional_time_nanos||strict_date_optional_time||epoch_millis"
          }
        }
      }
    }
  }'

# 등록 확인
curl -s "http://localhost:9200/_index_template/postgres_template?pretty"
```

#### 6. Elasticsearch Sink 커넥터 등록
Postgres → Kafka 토픽 (`postgres.public.users`) → **Elasticsearch 인덱스 (`postgres.public.users`)** 로 흘려보낸다.

```sh
# Sink 커넥터 등록 (이 시점에 ES 인덱스가 자동 생성되며 template 매핑이 적용됨)
curl -X POST -H "Content-Type:application/json" http://localhost:8083/connectors --data @connector-configs/es_sink.json
# 상태 확인
curl -X GET http://localhost:8083/connectors/elasticsearch-users-sink/status | jq
# last_login 이 date 로 매핑됐는지 확인
curl -s "http://localhost:9200/postgres.public.users/_mapping?pretty"
```

> 이미 인덱스가 잘못된 매핑(text)으로 생성된 상태라면 인덱스 삭제 + offset 리셋 후 Sink 재등록 필요:
> ```sh
> curl -X DELETE http://localhost:8083/connectors/elasticsearch-users-sink
> curl -X DELETE http://localhost:9200/postgres.public.users
> docker exec -it broker kafka-consumer-groups.sh \
>   --bootstrap-server broker:9092 \
>   --group connect-elasticsearch-users-sink \
>   --reset-offsets --to-earliest --topic postgres.public.users --execute
> curl -X POST -H "Content-Type:application/json" http://localhost:8083/connectors --data @connector-configs/es_sink.json
> ```

#### 7. Elasticsearch 동기화 확인
```sh
# 인덱스 목록
curl -s "http://localhost:9200/_cat/indices?v"

# 전체 문서 조회 (id=1 은 UPDATE 반영, id=3 은 INSERT, id=2 는 DELETE 되어 없어야 함)
curl -s "http://localhost:9200/postgres.public.users/_search?pretty"

# 삭제된 문서 단건 조회 → found:false 가 정상
curl -s "http://localhost:9200/postgres.public.users/_doc/2?pretty"

# 업데이트된 문서 확인
curl -s "http://localhost:9200/postgres.public.users/_doc/1?pretty"
```

#### 8. Kibana 에서 조회
ES 인덱스가 Kibana 에 자동 노출되지 않으므로 **Data View** 를 먼저 만든다. API 한 번으로 끝낸다.

```sh
curl -X POST "http://localhost:5601/api/data_views/data_view" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "data_view": {
      "name": "postgres-users",
      "title": "postgres.public.users",
      "timeFieldName": "last_login"
    }
  }'
```

브라우저 `http://localhost:5601` → `Analytics → Discover` → `postgres-users` 선택. 시간 범위는 데이터 시점에 맞춰 조정 (예: "Last 24 hours"). 추가 CDC 발생 시 새로고침으로 반영 확인.

```sql
-- 추가 INSERT 예제 (psql 에서 실행)
INSERT INTO public.users (id, first_name, last_name, email, gender, ip_address, last_login, account_balance, country, favorite_color) VALUES
  (4, 'Three', 'Kim', 'three@example.com', 'F', '10.0.0.4', NOW(), 1000.50, 'KR', 'red'),
  (5, 'Four',  'Lee', 'four@example.com',  'M', '10.0.0.5', NOW(),  250.00, 'US', 'blue');
```

#### 9. Replication Slot / Publication 확인
```sh
docker exec -it postgres psql -U postgres -d testdb -c "SELECT slot_name, plugin, active FROM pg_replication_slots;"
docker exec -it postgres psql -U postgres -d testdb -c "SELECT pubname, puballtables FROM pg_publication;"
```

#### 10. 커넥터 삭제 및 정리
```sh
# 커넥터 삭제
curl -X DELETE http://localhost:8083/connectors/elasticsearch-users-sink
curl -X DELETE http://localhost:8083/connectors/postgres-cdc-users-source

# Replication Slot 정리 (Source 커넥터 삭제 후에도 슬롯은 남아있을 수 있음)
docker exec -it postgres psql -U postgres -d testdb -c "SELECT pg_drop_replication_slot('users_slot');"

# Publication 정리
docker exec -it postgres psql -U postgres -d testdb -c "DROP PUBLICATION IF EXISTS users_publication;"

# ES 인덱스 / Kibana Data View / Index Template 정리 (필요 시)
curl -X DELETE http://localhost:9200/postgres.public.users
curl -X DELETE "http://localhost:5601/api/data_views/data_view/<data-view-id>" -H "kbn-xsrf: true"
curl -X DELETE "http://localhost:9200/_index_template/postgres_template"
```
