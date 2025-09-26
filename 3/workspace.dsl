workspace {
    name "Сервис доставки - Микросервисная архитектура с базой данных"
    description "Система управления пользователями и заказами на доставку с микросервисной архитектурой и PostgreSQL"

    !identifiers hierarchical

    model {
        admin = person "Администратор" {
            description "Управление пользователями и заказами. Полный доступ к системе."
        }

        client = person "Клиент" {
            description "Создание и управление заказами на доставку. Просмотр статуса заказов."
        }

        courier = person "Курьер" {
            description "Просмотр назначенных заказов, обновление статуса доставки."
        }

        warehouseManager = person "Менеджер склада" {
            description "Управление товарами на складе, обновление статусов заказов."
        }

        deliverySystem = softwareSystem "Сервис доставки" {
            description "Микросервисная система управления пользователями и заказами с PostgreSQL"

            authService = container "Auth Service" {
                technology "Python, FastAPI, JWT, asyncpg"
                description "Сервис аутентификации и авторизации пользователей"
            }

            ordersService = container "Orders Service" {
                technology "Python, FastAPI, asyncpg"
                description "Сервис управления заказами на доставку"
            }

            postgresDb = container "PostgreSQL Database" {
                technology "PostgreSQL 14"
                description "База данных для хранения пользователей, заказов и адресов"
            }
        }

        externalAuth = softwareSystem "External Auth System" {
            description "Внешняя система аутентификации (JWT токены)"
        }

        admin -> deliverySystem.authService "Управление пользователями" HTTPS
        client -> deliverySystem.ordersService "Создание и просмотр заказов" HTTPS
        courier -> deliverySystem.ordersService "Обновление статуса заказов" HTTPS
        warehouseManager -> deliverySystem.ordersService "Управление товарами" HTTPS

        deliverySystem.ordersService -> deliverySystem.authService "Валидация токенов" HTTPS
        deliverySystem.authService -> deliverySystem.postgresDb "Чтение/запись пользователей" SQL
        deliverySystem.ordersService -> deliverySystem.postgresDb "Чтение/запись заказов" SQL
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

        dynamic deliverySystem "updateOrderStatus" "Обновление статуса заказа" {
            courier -> deliverySystem.ordersService "PUT /api/v1/orders/{id}/status"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> deliverySystem.postgresDb "Обновление статуса"
            deliverySystem.postgresDb -> deliverySystem.ordersService "Подтверждение обновления"
            deliverySystem.ordersService -> courier "Статус обновлен"
            autolayout lr
        }

        dynamic deliverySystem "getUserOrders" "Получение заказов пользователя" {
            client -> deliverySystem.ordersService "GET /api/v1/orders/"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> deliverySystem.postgresDb "Запрос заказов"
            deliverySystem.postgresDb -> deliverySystem.ordersService "Список заказов"
            deliverySystem.ordersService -> client "Заказы пользователя"
            autolayout lr
        }

        theme default
    }
}