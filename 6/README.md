# Лабораторная работа 6: CQRS архитектура с Kafka и кэшированием

## Описание

Шестая лабораторная работа реализует **CQRS (Command Query Responsibility Segregation) паттерн** с использованием Apache Kafka для разделения операций записи и чтения. Система использует событийную архитектуру с Kafka, Redis кэшированием, PostgreSQL для основных данных и MongoDB для аналитики.

## Архитектура

### Сервисы

#### Auth Service (Порт 8000)
- **Технологии**: Python, FastAPI, JWT, PostgreSQL, asyncpg, Redis
- **Функциональность**:
  - Аутентификация пользователей
  - Управление пользователями (CRUD операции)
  - Генерация и валидация JWT токенов
  - Роли пользователей (client, admin, courier, warehouse_manager)
  - Интеграция с PostgreSQL
  - **Кэширование пользователей в Redis**

#### Orders Service - Write Side (Порт 8001)
- **Технологии**: Python, FastAPI, confluent-kafka, Redis
- **Функциональность**:
  - **CQRS Write Side**: Отправка заказов в Kafka
  - Интеграция с Auth Service для аутентификации
  - Валидация заказов и адресов доставки
  - **Write-through кэширование в Redis**
  - Асинхронная обработка через Kafka

#### Orders Consumer - Read Side
- **Технологии**: Python, confluent-kafka, psycopg2
- **Функциональность**:
  - **CQRS Read Side**: Чтение заказов из Kafka
  - Запись заказов в PostgreSQL
  - Обработка событий заказов
  - Обеспечение консистентности данных

#### Analytics Service (Порт 8002)
- **Технологии**: Python, FastAPI, MongoDB, motor, Redis
- **Функциональность**:
  - Сбор событий пользователей (клики, просмотры страниц, действия)
  - Хранение событий в MongoDB
  - Анализ и статистика событий
  - Интеграция с Auth Service для аутентификации
  - **Кэширование статистики в Redis**

#### PostgreSQL Database (Порт 5432)
- **Технологии**: PostgreSQL 14
- **База данных**: `delivery_system`
- **Функциональность**:
  - Хранение пользователей (таблица `users`)
  - Хранение заказов (таблица `orders`)
  - Хранение адресов (таблица `addresses`)
  - Транзакционная целостность данных

#### MongoDB Database (Порт 27017)
- **Технологии**: MongoDB 5.0
- **База данных**: `analytics_service`
- **Функциональность**:
  - Хранение событий аналитики (коллекция `events`)
  - Гибкая схема для различных типов событий
  - Высокая производительность для записи событий

#### Redis Cache (Порт 6379)
- **Технологии**: Redis 7
- **Функциональность**:
  - Кэширование пользователей
  - **Write-through кэширование заказов**
  - Кэширование статистики аналитики
  - Сессии пользователей
  - Временное хранение токенов

#### Kafka Broker (Порт 9092)
- **Технологии**: Apache Kafka 7.4.0 KRaft
- **Функциональность**:
  - **CQRS паттерн**: Разделение операций записи и чтения
  - Асинхронная обработка заказов
  - Обеспечение отказоустойчивости
  - Событийная архитектура
  - **KRaft режим**: Работа без Zookeeper для упрощения архитектуры


### API Версионирование и структура URL

Все API endpoints используют следующую структуру:
- **Версионирование**: `/api/v1/` - для версионирования API
- **Префикс сервиса**: `/api/v1/{service_name}/` - для разделения сервисов
- **Ресурс**: `/api/v1/{service_name}/{resource}/` - для конкретных ресурсов

#### Auth Service Endpoints
- `POST /api/v1/auth/token` - Получение JWT токена
- `GET /api/v1/auth/users/me` - Получение информации о текущем пользователе
- `GET /api/v1/auth/users/` - Список всех пользователей (только для админов)
- `POST /api/v1/auth/users/` - Создание нового пользователя
- `GET /api/v1/auth/users/{user_id}` - Получение информации о пользователе
- `PUT /api/v1/auth/users/{user_id}` - Обновление пользователя
- `DELETE /api/v1/auth/users/{user_id}` - Удаление пользователя
- `GET /health` - Проверка состояния сервиса

#### Orders Service Endpoints
- `POST /api/v1/orders/` - Создание нового заказа
- `GET /api/v1/orders/` - Получение списка заказов пользователя
- `GET /api/v1/orders/{order_id}` - Получение информации о заказе
- `PUT /api/v1/orders/{order_id}/status` - Обновление статуса заказа
- `DELETE /api/v1/orders/{order_id}` - Удаление заказа
- `GET /health` - Проверка состояния сервиса

#### Analytics Service Endpoints
- `POST /api/v1/analytics/events/` - Создание нового события
- `GET /api/v1/analytics/events/` - Получение списка событий с фильтрацией
- `GET /api/v1/analytics/events/{event_id}` - Получение информации о событии
- `GET /api/v1/analytics/stats/summary` - Получение сводной статистики
- `GET /health` - Проверка состояния сервиса

## CQRS архитектура

### Принципы CQRS

**Command Query Responsibility Segregation (CQRS)** - это архитектурный паттерн, который разделяет операции чтения и записи данных:

#### Write Side (Orders Service)
- **Команды**: Создание заказов
- **Технологии**: FastAPI + Kafka Producer
- **Процесс**: 
  1. Получение запроса на создание заказа
  2. Валидация данных
  3. Отправка в Kafka
  4. Write-through кэширование в Redis
  5. Быстрый ответ клиенту

#### Read Side (Orders Consumer)
- **Запросы**: Чтение заказов из БД
- **Технологии**: Kafka Consumer + PostgreSQL
- **Процесс**:
  1. Чтение сообщений из Kafka
  2. Запись в PostgreSQL
  3. Обеспечение консистентности данных

### Преимущества CQRS с Kafka

1. **Масштабируемость**: Write и Read стороны могут масштабироваться независимо
2. **Производительность**: Быстрая запись в Kafka + кэширование
3. **Отказоустойчивость**: Если БД недоступна, заказы сохраняются в Kafka
4. **Асинхронность**: Клиент получает быстрый ответ, обработка происходит асинхронно
5. **Консистентность**: Eventually consistent модель с гарантией доставки

## Кэширование и производительность

### Redis кэширование

#### Стратегии кэширования:
1. **Кэширование пользователей** - кэширование данных пользователей для быстрого доступа
2. **Кэширование заказов** - кэширование часто запрашиваемых заказов
3. **Кэширование статистики** - кэширование результатов аналитических запросов
4. **Кэширование сессий** - хранение активных сессий пользователей

#### Время жизни кэша (TTL):
- **Пользователи**: 15 минут
- **Заказы**: 10 минут
- **Статистика**: 5 минут
- **Сессии**: 30 минут

### Результаты тестирования производительности

Согласно файлу `measuremnts_wrk.md`, добавление Redis кэширования показало значительное улучшение производительности:

| Сценарий | Метрика | Без кэширования | С кэшированием (Redis) | Улучшение |
|----------|---------|-----------------|------------------------|-----------|
| **1 Thread, 10 Connections** | **Latency Avg** | 242.00ms | 96.80ms | **60% быстрее** |
| | **Requests/sec** | 40.60 | 52.78 | **30% больше** |
| **5 Threads, 10 Connections** | **Latency Avg** | 256.02ms | 102.41ms | **60% быстрее** |
| | **Requests/sec** | 38.31 | 49.80 | **30% больше** |
| **10 Threads, 10 Connections** | **Latency Avg** | 258.41ms | 97.10ms | **62% быстрее** |
| | **Requests/sec** | 37.64 | 52.44 | **39% больше** |

## Запуск системы

### Предварительные требования
- Docker и Docker Compose
- Порты 8000, 8001, 8002, 5432, 27017, 6379 должны быть свободны

### Запуск
```bash
cd 5
docker-compose up --build
```

### Остановка
```bash
docker-compose down
```

### Остановка с удалением данных
```bash
docker-compose down -v
```

## Предустановленные пользователи

При запуске системы автоматически создаются следующие пользователи:

| Username | Password | Role | Описание |
|----------|----------|------|----------|
| `admin` | `secret` | admin | Администратор системы с полными правами |
| `client1` | `client123` | client | Тестовый клиент для демонстрации |

## API Документация

- **Auth Service Swagger**: http://localhost:8000/docs
- **Orders Service Swagger**: http://localhost:8001/docs
- **Analytics Service Swagger**: http://localhost:8002/docs

## Тестирование API

### 1. Получение токена (используя предустановленного пользователя)

```bash
curl -X POST "http://localhost:8000/api/v1/auth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=admin&password=secret"
```

### 2. Создание события аналитики

```bash
curl -X POST "http://localhost:8002/api/v1/analytics/events/" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{
    "event_type": "page_view",
    "user_id": 1,
    "session_id": "test_session_123",
    "page_url": "/orders",
    "properties": {
      "page_title": "Orders Page"
    }
  }'
```

### 3. Создание заказа

```bash
curl -X POST "http://localhost:8001/api/v1/orders/" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{
    "client_id": 1,
    "items": [
      {
        "product_id": 1,
        "name": "Test Product",
        "quantity": 2,
        "price": 15.99
      }
    ],
    "payment_method": "card",
    "delivery_type": "standard",
    "delivery_address": {
      "street": "123 Main St",
      "city": "Test City",
      "postal_code": "12345",
      "country": "USA"
    },
    "notes": "Test order"
  }'
```

## Мониторинг и логи

### Health Checks
- Auth Service: http://localhost:8000/health
- Orders Service: http://localhost:8001/health
- Analytics Service: http://localhost:8002/health
- Redis: `redis-cli -a redis123 ping`

### Логи сервисов
```bash
# Логи всех сервисов
docker-compose logs

# Логи конкретного сервиса
docker-compose logs auth-service
docker-compose logs orders-service
docker-compose logs analytics-service
docker-compose logs redis
```

### Мониторинг Redis
```bash
# Подключение к Redis
docker exec -it redis redis-cli -a redis123

# Просмотр ключей
KEYS *

# Информация о памяти
INFO memory

# Статистика
INFO stats
```

## Основные изменения по сравнению с пятой лабораторной

1. **CQRS паттерн** - разделение операций записи и чтения для заказов
2. **Apache Kafka** - брокер сообщений для асинхронной обработки
3. **Orders Consumer** - отдельный сервис для обработки заказов из Kafka
4. **Write-through кэширование** - заказы кэшируются сразу после отправки в Kafka
5. **Событийная архитектура** - использование событий для координации между сервисами
6. **Отказоустойчивость** - заказы сохраняются в Kafka даже при недоступности БД
7. **Масштабируемость** - независимое масштабирование Write и Read сторон
8. **Zookeeper** - координатор для Kafka кластера

## Архитектурные преимущества

- **CQRS**: Разделение операций записи и чтения для лучшей производительности
- **Событийная архитектура**: Асинхронная обработка через Kafka
- **Отказоустойчивость**: Заказы сохраняются в Kafka при недоступности БД
- **Масштабируемость**: Независимое масштабирование Write и Read сторон
- **Производительность**: Быстрая запись в Kafka + write-through кэширование
- **Консистентность**: Eventually consistent модель с гарантией доставки
- **Мониторинг**: Полная видимость CQRS потока и производительности системы

## Конфигурация Kafka

### Переменные окружения:
- `KAFKA_BOOTSTRAP_SERVERS=kafka:29092` - адреса Kafka брокеров
- `KAFKA_ORDERS_TOPIC=orders` - топик для заказов
- `KAFKA_NODE_ID=1` - идентификатор узла Kafka (KRaft режим)

### Настройки производительности:
- **Replication Factor**: 1 (для разработки)
- **Partitions**: 1 (для простоты)
- **Acknowledgment**: all (гарантия доставки)
- **Retries**: 3 (повторы при ошибках)
- **Compression**: gzip (сжатие сообщений)
- **KRaft режим**: Упрощенная архитектура без Zookeeper

## Конфигурация Redis

### Переменные окружения:
- `REDIS_HOST=redis` - хост Redis сервера
- `REDIS_PORT=6379` - порт Redis сервера
- `REDIS_PASSWORD=redis123` - пароль для Redis

### Настройки производительности:
- **Максимальная память**: 512MB
- **Политика вытеснения**: allkeys-lru
- **Персистентность**: RDB + AOF
- **Таймауты**: 30 секунд для операций

## Инструменты для тестирования производительности

В папке `mongo_tools/` находятся скрипты для работы с MongoDB и измерения производительности:

- `mongo_indexes_creator.py` - Создание индексов для оптимизации запросов
- `mongo_test_data_inserter.py` - Вставка тестовых данных

### Запуск инструментов
```bash
# Создание индексов
python mongo_tools/mongo_indexes_creator.py

# Вставка тестовых данных
python mongo_tools/mongo_test_data_inserter.py
```
