workspace {
    name "Сервис доставки - Микросервисная архитектура с аналитикой"
    description "Система управления пользователями, заказами и аналитикой с микросервисной архитектурой, PostgreSQL и MongoDB"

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
            description "Микросервисная система управления пользователями, заказами и аналитикой"

            authService = container "Auth Service" {
                technology "Python, FastAPI, JWT, asyncpg"
                description "Сервис аутентификации и авторизации пользователей"
            }

            ordersService = container "Orders Service" {
                technology "Python, FastAPI, asyncpg"
                description "Сервис управления заказами на доставку"
            }

            analyticsService = container "Analytics Service" {
                technology "Python, FastAPI, motor"
                description "Сервис сбора и анализа событий пользователей"
            }

            postgresDb = container "PostgreSQL Database" {
                technology "PostgreSQL 14"
                description "База данных для хранения пользователей, заказов и адресов"
            }

            mongoDb = container "MongoDB Database" {
                technology "MongoDB 5.0"
                description "База данных для хранения событий аналитики"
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
            deliverySystem.authService -> deliverySystem.postgresDb "Проверка учетных данных"
            deliverySystem.postgresDb -> deliverySystem.authService "Данные пользователя"
            deliverySystem.authService -> client "Возвращает JWT токен"
            autolayout lr
        }

        dynamic deliverySystem "createOrder" "Создание заказа" {
            client -> deliverySystem.ordersService "POST /api/v1/orders/"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> deliverySystem.postgresDb "Сохранение заказа"
            deliverySystem.postgresDb -> deliverySystem.ordersService "Подтверждение сохранения"
            deliverySystem.ordersService -> client "Заказ создан"
            autolayout lr
        }

        dynamic deliverySystem "trackEvent" "Отслеживание события" {
            client -> deliverySystem.analyticsService "POST /api/v1/analytics/events/"
            deliverySystem.analyticsService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.analyticsService "Подтверждение аутентификации"
            deliverySystem.analyticsService -> deliverySystem.mongoDb "Сохранение события"
            deliverySystem.mongoDb -> deliverySystem.analyticsService "Подтверждение сохранения"
            deliverySystem.analyticsService -> client "Событие зарегистрировано"
            autolayout lr
        }

        dynamic deliverySystem "getAnalytics" "Получение аналитики" {
            admin -> deliverySystem.analyticsService "GET /api/v1/analytics/stats/summary"
            deliverySystem.analyticsService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.analyticsService "Подтверждение аутентификации"
            deliverySystem.analyticsService -> deliverySystem.mongoDb "Запрос статистики"
            deliverySystem.mongoDb -> deliverySystem.analyticsService "Статистические данные"
            deliverySystem.analyticsService -> admin "Аналитические отчеты"
            autolayout lr
        }

        theme default
    }
}