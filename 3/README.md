# Лабораторная работа 3: Микросервисная архитектура с базой данных

## Описание

Третья лабораторная работа расширяет архитектуру из второй лабораторной работы, добавляя интеграцию с базой данных PostgreSQL. Система теперь использует реальную базу данных вместо in-memory хранилища.

## Архитектура

### Сервисы

#### Auth Service (Порт 8000)
- **Технологии**: Python, FastAPI, JWT, PostgreSQL, asyncpg
- **Функциональность**:
  - Аутентификация пользователей
  - Управление пользователями (CRUD операции)
  - Генерация и валидация JWT токенов
  - Роли пользователей (client, admin, courier, warehouse_manager)
  - Интеграция с PostgreSQL

#### Orders Service (Порт 8001)
- **Технологии**: Python, FastAPI, PostgreSQL, asyncpg
- **Функциональность**:
  - Управление заказами на доставку
  - Интеграция с Auth Service для аутентификации
  - Управление статусами заказов
  - Валидация заказов и адресов доставки
  - Интеграция с PostgreSQL

#### PostgreSQL Database (Порт 5432)
- **Технологии**: PostgreSQL 14
- **База данных**: `delivery_system`
- **Функциональность**:
  - Хранение пользователей (таблица `users`)
  - Хранение заказов (таблица `orders`)
  - Хранение адресов (таблица `addresses`)
  - Транзакционная целостность данных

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

#### Orders Service Endpoints
- `POST /api/v1/orders/` - Создание нового заказа
- `GET /api/v1/orders/` - Список заказов пользователя
- `GET /api/v1/orders/{order_id}` - Получение информации о заказе
- `PUT /api/v1/orders/{order_id}/status` - Обновление статуса заказа
- `DELETE /api/v1/orders/{order_id}` - Удаление заказа

#### Health Check Endpoints
- `GET /health` - Проверка состояния сервиса (доступно в обоих сервисах)

## База данных

### Схема базы данных

#### Таблица users
```sql
CREATE TABLE users (
    user_id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    full_name VARCHAR(100),
    role VARCHAR(20) NOT NULL,
    hashed_password VARCHAR(255) NOT NULL,
    disabled BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

#### Таблица orders
```sql
CREATE TABLE orders (
    order_id SERIAL PRIMARY KEY,
    client_id INTEGER REFERENCES users(user_id),
    items JSONB NOT NULL,
    total_amount DECIMAL(10,2) NOT NULL,
    status VARCHAR(20) DEFAULT 'created',
    payment_method VARCHAR(20) NOT NULL,
    delivery_type VARCHAR(20) NOT NULL,
    delivery_address JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    delivered_at TIMESTAMP,
    estimated_delivery DATE,
    notes TEXT
);
```

## Запуск системы

### Требования
- Docker и Docker Compose
- Python 3.8+ (для локальной разработки)

### Запуск через Docker Compose

```bash
# Переход в директорию лабораторной работы
cd 3/

# Запуск всех сервисов
docker-compose up --build

# Запуск в фоновом режиме
docker-compose up -d --build
```

### Проверка работы

1. **Auth Service**: http://localhost:8000
2. **Orders Service**: http://localhost:8001
3. **PostgreSQL**: localhost:5432
4. **Health Check Auth**: http://localhost:8000/health
5. **Health Check Orders**: http://localhost:8001/health

### API Документация

- **Auth Service Swagger**: http://localhost:8000/docs
- **Orders Service Swagger**: http://localhost:8001/docs

## Предустановленные пользователи

При запуске системы автоматически создаются следующие пользователи:

| Username | Password | Role | Описание |
|----------|----------|------|----------|
| `admin` | `secret` | admin | Администратор системы с полными правами |
| `client1` | `client123` | client | Тестовый клиент для демонстрации |

## Тестирование API

### 1. Получение токена (используя предустановленного пользователя)

```bash
curl -X POST "http://localhost:8000/api/v1/auth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=admin&password=secret"
```

### 2. Создание нового пользователя

```bash
curl -X POST "http://localhost:8000/api/v1/auth/users/" \
  -H "Content-Type: application/json" \
  -d '{
    "username": "testuser",
    "password": "TestPass123",
    "full_name": "Test User",
    "roles": ["client"]
  }'
```

### 3. Получение токена для нового пользователя

```bash
curl -X POST "http://localhost:8000/api/v1/auth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "username=testuser&password=TestPass123"
```

### 4. Создание заказа

```bash
curl -X POST "http://localhost:8001/api/v1/orders/" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -d '{
    "client_id": 2,
    "items": [
      {
        "product_id": 1,
        "name": "Test Product",
        "quantity": 2,
        "price": 100.50
      }
    ],
    "payment_method": "card",
    "delivery_type": "standard",
    "delivery_address": {
      "street": "Test Street 123",
      "city": "Test City",
      "postal_code": "12345",
      "country": "Test Country"
    }
  }'
```

## Структура проекта

```
3/
├── auth_service/
│   ├── docker/
│   │   └── Dockerfile
│   └── main.py
├── orders_service/
│   ├── docker/
│   │   └── Dockerfile
│   └── main.py
├── docker-compose.yml
├── init_db.sql
├── openapi.yml
├── requirements.txt
└── README.md
```

## Реализованная функциональность

1. **Микросервисная архитектура**: Система разделена на два независимых сервиса
2. **API версионирование**: Все endpoints используют префикс `/api/v1/`
3. **Префиксы сервисов**: Добавлены префиксы `/auth/` и `/orders/` для разделения сервисов
4. **JWT аутентификация**: Реализована система токенов для межсервисного взаимодействия
5. **База данных PostgreSQL**: Интеграция с реальной базой данных
6. **Асинхронная работа**: Использование asyncpg для асинхронной работы с БД
7. **Health checks**: Добавлены endpoints для мониторинга состояния сервисов
8. **API документация**: Обновлена OpenAPI спецификация
9. **Контейнеризация**: Настроена оркестрация сервисов с зависимостями
10. **Масштабируемость**: Структура URL поддерживает добавление новых микросервисов
