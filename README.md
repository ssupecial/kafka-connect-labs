# Connector 목록
| 번호 | 이름    | 링크          | 라이센스 |
|------|---------|----------------|--------|
| 1    | Spooldir   | https://www.confluent.io/hub/confluentinc/kafka-connect-spooldir   | Apache License 2.0 | 
| 2    | JDBC       | https://www.confluent.io/hub/confluentinc/kafka-connect-jdbc | Confluent Community License |

---

# 플러그인 준비
```sh
mkdir -p kafka-connect-plugins
unzip plugin-zips/confluentinc-kafka-connect-spooldir-2.0.71.zip -d kafka-connect-plugins
unzip plugin-zips/debezium-debezium-connector-postgresql-3.2.6-1.zip -d kafka-connect-plugins
unzip plugin-zips/confluentinc-kafka-connect-elasticsearch-15.1.1.zip -d kafka-connect-plugins
```

# Spooldir 세팅
```sh
mkdir -p spooldir/{error,finished,input}
```

# 설치
```sh
docker compose up -d
```

