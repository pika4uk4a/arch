# Лабораторная работа 2: Микросервисная архитектура с аутентификацией

## Описание

Вторая лабораторная работа расширяет базовую архитектуру из первой лабораторной работы, добавляя микросервисную архитектуру с разделением на два основных сервиса:

1. **Auth Service** - сервис аутентификации и авторизации
2. **Orders Service** - сервис управления заказами на доставку

## Архитектура

### Сервисы

#### Auth Service (Порт 8000)
- **Технологии**: Python, FastAPI, JWT
- **Функциональность**:
  - Аутентификация пользователей
  - Управление пользователями (CRUD операции)
  - Генерация и валидация JWT токенов
  - Роли пользователей (client, admin, courier)

#### Orders Service (Порт 8001)
- **Технологии**: Python, FastAPI
- **Функциональность**:
  - Управление заказами на доставку
  - Интеграция с Auth Service для аутентификации
  - Управление статусами заказов
  - Валидация заказов и адресов доставки

### API Версионирование и структура URL

Все API endpoints используют следующую структуру:
- **Версионирование**: `/api/v1/` - для версионирования API
- **Префикс сервиса**: `/api/v1/{service_name}/` - для разделения сервисов
- **Ресурс**: `/api/v1/{service_name}/{resource}/` - для конкретных ресурсов

Это позволяет избежать конфликтов между сервисами при добавлении новых микросервисов.

**Примеры URL для будущих сервисов:**
- `http://localhost:8002/api/v1/analytics/events/` - для аналитики
- `http://localhost:8003/api/v1/notifications/messages/` - для уведомлений
- `http://localhost:8004/api/v1/payments/transactions/` - для платежей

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

## Запуск системы

### Требования
- Docker и Docker Compose
- Python 3.8+ (для локальной разработки)

### Запуск через Docker Compose

```bash
# Переход в директорию лабораторной работы
cd 2/

# Запуск всех сервисов
docker-compose up --build

# Запуск в фоновом режиме
docker-compose up -d --build
```

### Проверка работы

1. **Auth Service**: http://localhost:8000
2. **Orders Service**: http://localhost:8001
3. **Health Check Auth**: http://localhost:8000/health
4. **Health Check Orders**: http://localhost:8001/health

### API Документация

- **Auth Service Swagger**: http://localhost:8000/docs
- **Orders Service Swagger**: http://localhost:8001/docs

#### Авторизация в Swagger UI

1. Откройте Swagger UI для нужного сервиса
2. Нажмите кнопку "Authorize" (зеленая кнопка в правом верхнем углу)
3. Введите данные предустановленного пользователя:
   - **username**: `admin`
   - **password**: `secret`
4. Нажмите "Authorize"
5. Теперь вы можете тестировать все protected endpoints

## Предустановленные пользователи

При запуске системы автоматически создается мастер пользователь:

| Username | Password | Role | Описание |
|----------|----------|------|----------|
| `admin` | `secret` | admin | Администратор системы с полными правами |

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
2/
├── auth_service/
│   ├── docker/
│   │   └── Dockerfile
│   └── main.py
├── orders_service/
│   ├── docker/
│   │   └── Dockerfile
│   └── main.py
├── docker-compose.yml
├── openapi.yml
├── requirements.txt
└── README.md
```

## Реализованная функциональность

1. **Микросервисная архитектура**: Система разделена на два независимых сервиса
2. **API версионирование**: Все endpoints используют префикс `/api/v1/`
3. **Префиксы сервисов**: Добавлены префиксы `/auth/` и `/orders/` для разделения сервисов
4. **JWT аутентификация**: Реализована система токенов для межсервисного взаимодействия
5. **Health checks**: Добавлены endpoints для мониторинга состояния сервисов
6. **API документация**: Обновлена OpenAPI спецификация
7. **Контейнеризация**: Настроена оркестрация сервисов с зависимостями
8. **Масштабируемость**: Структура URL поддерживает добавление новых микросервисов
