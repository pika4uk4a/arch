workspace {
    name "Сервис доставки - CQRS архитектура с Kafka и кэшированием"
    description "Система управления пользователями, заказами и аналитикой с CQRS паттерном, Kafka, PostgreSQL, MongoDB и Redis кэшированием"

    !identifiers hierarchical

    model {
        admin = person "Администратор" {
            description "Управление пользователями, заказами и аналитикой. Полный доступ к системе."
        }

        client = person "Клиент" {
            description "Создание и управление заказами на доставку. Просмотр статуса заказов. Генерация событий аналитики."
        }

        courier = person "Курьер" {
            description "Просмотр назначенных заказов, обновление статуса доставки. Генерация событий аналитики."
        }

        warehouseManager = person "Менеджер склада" {
            description "Управление товарами на складе, обновление статусов заказов. Генерация событий аналитики."
        }

        deliverySystem = softwareSystem "Сервис доставки" {
            description "CQRS система управления пользователями, заказами и аналитикой с Kafka, кэшированием и событийной архитектурой"

            authService = container "Auth Service" {
                technology "Python, FastAPI, JWT, asyncpg, redis-py"
                description "Сервис аутентификации и авторизации пользователей с кэшированием"
            }

            ordersService = container "Orders Service (Write Side)" {
                technology "Python, FastAPI, confluent-kafka, redis-py"
                description "CQRS Write Side: отправка заказов в Kafka и write-through кэширование"
            }

            ordersConsumer = container "Orders Consumer (Read Side)" {
                technology "Python, confluent-kafka, psycopg2"
                description "CQRS Read Side: чтение заказов из Kafka и запись в PostgreSQL"
            }

            analyticsService = container "Analytics Service" {
                technology "Python, FastAPI, motor, redis-py"
                description "Сервис сбора и анализа событий пользователей с кэшированием"
            }

            postgresDb = container "PostgreSQL Database" {
                technology "PostgreSQL 14"
                description "База данных для хранения пользователей, заказов и адресов"
            }

            mongoDb = container "MongoDB Database" {
                technology "MongoDB 5.0"
                description "База данных для хранения событий аналитики"
            }

            redisCache = container "Redis Cache" {
                technology "Redis 7"
                description "Кэш для оптимизации производительности и хранения сессий"
            }

            kafkaBroker = container "Kafka Broker (KRaft)" {
                technology "Apache Kafka 7.4.0 KRaft"
                description "Брокер сообщений для CQRS паттерна с KRaft режимом (без Zookeeper)"
            }
        }

        externalAuth = softwareSystem "External Auth System" {
            description "Внешняя система аутентификации (JWT токены)"
        }

        admin -> deliverySystem.authService "Управление пользователями" HTTPS
        client -> deliverySystem.ordersService "Создание и просмотр заказов" HTTPS
        courier -> deliverySystem.ordersService "Обновление статуса заказов" HTTPS
        warehouseManager -> deliverySystem.ordersService "Управление товарами" HTTPS

        client -> deliverySystem.analyticsService "Отправка событий аналитики" HTTPS
        courier -> deliverySystem.analyticsService "Отправка событий аналитики" HTTPS
        warehouseManager -> deliverySystem.analyticsService "Отправка событий аналитики" HTTPS

        deliverySystem.ordersService -> deliverySystem.authService "Валидация токенов" HTTPS
        deliverySystem.analyticsService -> deliverySystem.authService "Валидация токенов" HTTPS
        deliverySystem.authService -> deliverySystem.postgresDb "Чтение/запись пользователей" SQL
        deliverySystem.analyticsService -> deliverySystem.mongoDb "Чтение/запись событий" MongoDB
        deliverySystem.authService -> externalAuth "Генерация JWT токенов" HTTPS

        // CQRS архитектура
        deliverySystem.ordersService -> deliverySystem.kafkaBroker "Отправка заказов (Write Side)" Kafka
        deliverySystem.ordersConsumer -> deliverySystem.kafkaBroker "Чтение заказов (Read Side)" Kafka
        deliverySystem.ordersConsumer -> deliverySystem.postgresDb "Запись заказов в БД" SQL

        // Кэширование
        deliverySystem.authService -> deliverySystem.redisCache "Кэширование пользователей" Redis
        deliverySystem.ordersService -> deliverySystem.redisCache "Write-through кэширование заказов" Redis
        deliverySystem.analyticsService -> deliverySystem.redisCache "Кэширование статистики" Redis
    }

    views {
        systemContext deliverySystem {
            include *
            autolayout lr
        }

        container deliverySystem {
            include *
            autolayout lr
        }

        dynamic deliverySystem "userAuthentication" "Аутентификация пользователя" {
            client -> deliverySystem.authService "POST /api/v1/auth/token"
            deliverySystem.authService -> deliverySystem.redisCache "Проверка кэша пользователя"
            deliverySystem.redisCache -> deliverySystem.authService "Данные из кэша"
            deliverySystem.authService -> deliverySystem.postgresDb "Проверка учетных данных (если нет в кэше)"
            deliverySystem.postgresDb -> deliverySystem.authService "Данные пользователя"
            deliverySystem.authService -> deliverySystem.redisCache "Сохранение в кэш"
            deliverySystem.authService -> client "Возвращает JWT токен"
            autolayout lr
        }

        dynamic deliverySystem "createOrderCQRS" "CQRS создание заказа" {
            client -> deliverySystem.ordersService "POST /api/v1/orders/"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> deliverySystem.kafkaBroker "Отправка заказа в Kafka (Write Side)"
            deliverySystem.kafkaBroker -> deliverySystem.ordersService "Подтверждение отправки"
            deliverySystem.ordersService -> deliverySystem.redisCache "Write-through кэширование"
            deliverySystem.ordersService -> client "Заказ отправлен в обработку"
            autolayout lr
        }

        dynamic deliverySystem "processOrderCQRS" "CQRS обработка заказа" {
            deliverySystem.kafkaBroker -> deliverySystem.ordersConsumer "Чтение заказа из Kafka (Read Side)"
            deliverySystem.ordersConsumer -> deliverySystem.postgresDb "Сохранение заказа в БД"
            deliverySystem.postgresDb -> deliverySystem.ordersConsumer "Подтверждение сохранения"
            deliverySystem.ordersConsumer -> deliverySystem.kafkaBroker "Подтверждение обработки"
            autolayout lr
        }


        dynamic deliverySystem "trackEvent" "Отслеживание события" {
            client -> deliverySystem.analyticsService "POST /api/v1/analytics/events/"
            deliverySystem.analyticsService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.analyticsService "Подтверждение аутентификации"
            deliverySystem.analyticsService -> deliverySystem.mongoDb "Сохранение события"
            deliverySystem.mongoDb -> deliverySystem.analyticsService "Подтверждение сохранения"
            deliverySystem.analyticsService -> deliverySystem.redisCache "Обновление статистики в кэше"
            deliverySystem.analyticsService -> client "Событие зарегистрировано"
            autolayout lr
        }

        dynamic deliverySystem "getCachedAnalytics" "Получение аналитики из кэша" {
            admin -> deliverySystem.analyticsService "GET /api/v1/analytics/stats/summary"
            deliverySystem.analyticsService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.analyticsService "Подтверждение аутентификации"
            deliverySystem.analyticsService -> deliverySystem.redisCache "Поиск статистики в кэше"
            deliverySystem.redisCache -> deliverySystem.analyticsService "Статистика из кэша"
            deliverySystem.analyticsService -> admin "Аналитические отчеты (из кэша)"
            autolayout lr
        }

        dynamic deliverySystem "getCachedOrder" "Получение заказа из кэша" {
            client -> deliverySystem.ordersService "GET /api/v1/orders/{id}"
            deliverySystem.ordersService -> deliverySystem.redisCache "Поиск в кэше"
            deliverySystem.redisCache -> deliverySystem.ordersService "Данные из кэша"
            deliverySystem.ordersService -> client "Заказ (из кэша)"
            autolayout lr
        }

        theme default
    }
}