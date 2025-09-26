workspace {
    name "Сервис доставки - Микросервисная архитектура с кэшированием"
    description "Система управления пользователями, заказами и аналитикой с микросервисной архитектурой, PostgreSQL, MongoDB и Redis кэшированием"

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
            description "Микросервисная система управления пользователями, заказами и аналитикой с кэшированием"

            authService = container "Auth Service" {
                technology "Python, FastAPI, JWT, asyncpg, redis-py"
                description "Сервис аутентификации и авторизации пользователей с кэшированием"
            }

            ordersService = container "Orders Service" {
                technology "Python, FastAPI, asyncpg, redis-py"
                description "Сервис управления заказами на доставку с кэшированием"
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
        deliverySystem.ordersService -> deliverySystem.postgresDb "Чтение/запись заказов" SQL
        deliverySystem.analyticsService -> deliverySystem.mongoDb "Чтение/запись событий" MongoDB
        deliverySystem.authService -> externalAuth "Генерация JWT токенов" HTTPS

        deliverySystem.authService -> deliverySystem.redisCache "Кэширование пользователей" Redis
        deliverySystem.ordersService -> deliverySystem.redisCache "Кэширование заказов" Redis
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

        dynamic deliverySystem "createOrder" "Создание заказа" {
            client -> deliverySystem.ordersService "POST /api/v1/orders/"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> deliverySystem.postgresDb "Сохранение заказа"
            deliverySystem.postgresDb -> deliverySystem.ordersService "Подтверждение сохранения"
            deliverySystem.ordersService -> deliverySystem.redisCache "Кэширование заказа"
            deliverySystem.ordersService -> client "Заказ создан"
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