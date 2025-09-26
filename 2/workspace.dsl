workspace {
    name "Сервис доставки - Микросервисная архитектура"
    description "Система управления пользователями и заказами на доставку с микросервисной архитектурой"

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

        deliverySystem = softwareSystem "Сервис доставки" {
            description "Микросервисная система управления пользователями и заказами"

            authService = container "Auth Service" {
                technology "Python, FastAPI, JWT"
                description "Сервис аутентификации и авторизации пользователей"
            }

            ordersService = container "Orders Service" {
                technology "Python, FastAPI"
                description "Сервис управления заказами на доставку"
            }
        }

        externalAuth = softwareSystem "External Auth System" {
            description "Внешняя система аутентификации (JWT токены)"
        }

        admin -> deliverySystem.authService "Управление пользователями" HTTPS
        client -> deliverySystem.ordersService "Создание и просмотр заказов" HTTPS
        courier -> deliverySystem.ordersService "Обновление статуса заказов" HTTPS

        deliverySystem.ordersService -> deliverySystem.authService "Валидация токенов" HTTPS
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
            deliverySystem.authService -> client "Возвращает JWT токен"
            autolayout lr
        }

        dynamic deliverySystem "createOrder" "Создание заказа" {
            client -> deliverySystem.ordersService "POST /api/v1/orders/"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> client "Заказ создан"
            autolayout lr
        }

        dynamic deliverySystem "updateOrderStatus" "Обновление статуса заказа" {
            courier -> deliverySystem.ordersService "PUT /api/v1/orders/{id}/status"
            deliverySystem.ordersService -> deliverySystem.authService "Валидация токена"
            deliverySystem.authService -> deliverySystem.ordersService "Подтверждение аутентификации"
            deliverySystem.ordersService -> courier "Статус обновлен"
            autolayout lr
        }

        theme default
    }
}