# Лабораторная работа 4: Микросервисная архитектура с аналитикой

## Описание

Четвертая лабораторная работа расширяет архитектуру из третьей лабораторной работы, добавляя сервис аналитики для сбора и анализа событий пользователей. Система теперь использует гибридную архитектуру с PostgreSQL для основных данных и MongoDB для аналитических событий.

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

#### Analytics Service (Порт 8002)
- **Технологии**: Python, FastAPI, MongoDB, motor
- **Функциональность**:
  - Сбор событий пользователей (клики, просмотры страниц, действия)
  - Хранение событий в MongoDB
  - Анализ и статистика событий
  - Интеграция с Auth Service для аутентификации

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

## Типы событий аналитики

### EventType
- `PAGE_VIEW` - Просмотр страницы
- `BUTTON_CLICK` - Клик по кнопке
- `FORM_SUBMIT` - Отправка формы
- `ORDER_CREATED` - Создание заказа
- `ORDER_UPDATED` - Обновление заказа
- `LOGIN` - Вход в систему
- `LOGOUT` - Выход из системы

### Структура события
```json
{
  "event_type": "PAGE_VIEW",
  "user_id": 123,
  "session_id": "abc123",
  "page_url": "/orders",
  "properties": {
    "page_title": "Orders Page",
    "referrer": "https://google.com"
  },
  "timestamp": "2025-09-26T14:30:00Z"
}
```

## Запуск системы

### Предварительные требования
- Docker и Docker Compose
- Порты 8000, 8001, 8002, 5432, 27017 должны быть свободны

### Запуск
```bash
cd 4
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
    "event_type": "PAGE_VIEW",
    "user_id": 1,
    "session_id": "test_session_123",
    "page_url": "/orders",
    "properties": {
      "page_title": "Orders Page"
    }
  }'
```

### 3. Получение статистики

```bash
curl -X GET "http://localhost:8002/api/v1/analytics/stats/summary" \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### 4. Создание заказа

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

### Логи сервисов
```bash
# Логи всех сервисов
docker-compose logs

# Логи конкретного сервиса
docker-compose logs auth-service
docker-compose logs orders-service
docker-compose logs analytics-service
```

## Инструменты для работы с MongoDB

В папке `mongo_tools/` находятся скрипты для работы с MongoDB:

- `mongo_indexes_creator.py` - Создание индексов для оптимизации запросов
- `mongo_test_data_inserter.py` - Вставка тестовых данных

### Запуск инструментов
```bash
# Создание индексов
python mongo_tools/mongo_indexes_creator.py

# Вставка тестовых данных
python mongo_tools/mongo_test_data_inserter.py
```

## Основные изменения по сравнению с третьей лабораторной

1. **Добавлен Analytics Service** - новый микросервис для сбора и анализа событий
2. **Интеграция с MongoDB** - добавлена NoSQL база данных для хранения событий
3. **Гибридная архитектура данных** - PostgreSQL для основных данных, MongoDB для аналитики
4. **Расширенная система событий** - поддержка различных типов событий пользователей
5. **Аналитические отчеты** - возможность получения статистики и аналитики
6. **API версионирование** - все endpoints используют `/api/v1/` префикс
7. **Улучшенный мониторинг** - health checks для всех сервисов

## Архитектурные преимущества

- **Масштабируемость**: Каждый сервис может масштабироваться независимо
- **Производительность**: MongoDB оптимизирован для записи событий
- **Гибкость**: Легко добавлять новые типы событий
- **Надежность**: Транзакционная целостность для основных данных
- **Аналитика**: Возможность глубокого анализа поведения пользователей
