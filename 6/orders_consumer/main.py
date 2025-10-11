import json
import logging
import os
import signal
import sys
import psycopg2
from psycopg2 import pool
from confluent_kafka import Consumer, KafkaError
from datetime import datetime
from typing import Dict, Any

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

class OrdersConsumer:
    def __init__(self):
        self.consumer = None
        self.database_pool = None
        self.running = True
        
        # Kafka конфигурация
        self.kafka_config = {
            'bootstrap.servers': os.getenv('KAFKA_BOOTSTRAP_SERVERS', 'kafka:29092'),
            'group.id': 'orders-consumer-group',
            'auto.offset.reset': 'earliest',
            'enable.auto.commit': False,
            'session.timeout.ms': 30000,
            'heartbeat.interval.ms': 10000
        }
        
        # PostgreSQL конфигурация
        self.db_config = {
            'host': os.getenv('DB_HOST', 'postgres'),
            'port': os.getenv('DB_PORT', '5432'),
            'user': os.getenv('DB_USER', 'postgres'),
            'password': os.getenv('DB_PASSWORD', 'postgres123'),
            'database': os.getenv('DB_NAME', 'delivery_system')
        }
        
        self.topic = os.getenv('KAFKA_ORDERS_TOPIC', 'orders')
        
        # Настройка обработки сигналов для graceful shutdown
        signal.signal(signal.SIGINT, self._signal_handler)
        signal.signal(signal.SIGTERM, self._signal_handler)
        
        self._initialize()
    
    def _signal_handler(self, signum, frame):
        """Обработчик сигналов для graceful shutdown"""
        logger.info(f"Received signal {signum}, shutting down gracefully...")
        self.running = False
    
    def _initialize(self):
        """Инициализация consumer и подключения к БД"""
        try:
            # Создаем consumer
            self.consumer = Consumer(self.kafka_config)
            logger.info("Kafka consumer created successfully")
            
            # Создаем пул подключений к БД
            self.database_pool = psycopg2.pool.SimpleConnectionPool(
                minconn=1,
                maxconn=5,
                **self.db_config
            )
            logger.info("Database connection pool created successfully")
            
            # Подписываемся на топик
            self.consumer.subscribe([self.topic])
            logger.info(f"Subscribed to topic: {self.topic}")
            
        except Exception as e:
            logger.error(f"Failed to initialize consumer: {str(e)}")
            sys.exit(1)
    
    def _get_db_connection(self):
        """Получает подключение к БД из пула"""
        try:
            return self.database_pool.getconn()
        except Exception as e:
            logger.error(f"Failed to get database connection: {str(e)}")
            return None
    
    def _return_db_connection(self, conn):
        """Возвращает подключение к БД в пул"""
        if conn:
            self.database_pool.putconn(conn)
    
    def _save_order_to_db(self, order_data: Dict[str, Any]) -> bool:
        """
        Сохраняет заказ в PostgreSQL
        
        Args:
            order_data: Данные заказа
            
        Returns:
            bool: True если заказ сохранен успешно, False иначе
        """
        conn = None
        try:
            conn = self._get_db_connection()
            if not conn:
                return False
            
            cursor = conn.cursor()
            
            # Проверяем, не существует ли уже заказ с таким ID
            cursor.execute("SELECT order_id FROM orders WHERE order_id = %s", (order_data['order_id'],))
            if cursor.fetchone():
                logger.warning(f"Order {order_data['order_id']} already exists, skipping...")
                return True
            
            # Вставляем основной заказ
            cursor.execute(
                """INSERT INTO orders (
                    order_id, client_id, total_amount, status, payment_method, 
                    delivery_type, delivery_address_id, created_at, updated_at, 
                    estimated_delivery, notes
                ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)""",
                (
                    order_data['order_id'],
                    order_data['client_id'],
                    order_data['total_amount'],
                    order_data['status'],
                    order_data['payment_method'],
                    order_data['delivery_type'],
                    order_data.get('delivery_address_id'),
                    order_data['created_at'],
                    order_data['updated_at'],
                    order_data.get('estimated_delivery'),
                    order_data.get('notes')
                )
            )
            
            # Вставляем товары заказа
            for item in order_data['items']:
                cursor.execute(
                    """INSERT INTO order_items (
                        order_id, product_id, name, quantity, price
                    ) VALUES (%s, %s, %s, %s, %s)""",
                    (
                        order_data['order_id'],
                        item['product_id'],
                        item['name'],
                        item['quantity'],
                        item['price']
                    )
                )
            
            # Если есть адрес доставки, сохраняем его
            if order_data.get('delivery_address'):
                address = order_data['delivery_address']
                cursor.execute(
                    """INSERT INTO addresses (
                        user_id, street, city, postal_code, country, is_default
                    ) VALUES (%s, %s, %s, %s, %s, %s)
                    RETURNING address_id""",
                    (
                        order_data['client_id'],
                        address['street'],
                        address['city'],
                        address['postal_code'],
                        address['country'],
                        False
                    )
                )
                address_id = cursor.fetchone()[0]
                
                # Обновляем заказ с ID адреса
                cursor.execute(
                    "UPDATE orders SET delivery_address_id = %s WHERE order_id = %s",
                    (address_id, order_data['order_id'])
                )
            
            conn.commit()
            logger.info(f"Order {order_data['order_id']} saved to database successfully")
            return True
            
        except Exception as e:
            logger.error(f"Failed to save order to database: {str(e)}")
            if conn:
                conn.rollback()
            return False
        finally:
            if conn:
                cursor.close()
                self._return_db_connection(conn)
    
    def _process_message(self, msg) -> bool:
        """
        Обрабатывает сообщение из Kafka
        
        Args:
            msg: Сообщение из Kafka
            
        Returns:
            bool: True если сообщение обработано успешно, False иначе
        """
        try:
            # Парсим JSON сообщение
            order_data = json.loads(msg.value().decode('utf-8'))
            logger.info(f"Processing order {order_data.get('order_id')} from Kafka")
            
            # Сохраняем заказ в БД
            success = self._save_order_to_db(order_data)
            
            if success:
                # Подтверждаем обработку сообщения
                self.consumer.commit(msg)
                logger.info(f"Order {order_data.get('order_id')} processed successfully")
                return True
            else:
                logger.error(f"Failed to process order {order_data.get('order_id')}")
                return False
                
        except json.JSONDecodeError as e:
            logger.error(f"Failed to decode message JSON: {str(e)}")
            return False
        except Exception as e:
            logger.error(f"Error processing message: {str(e)}")
            return False
    
    def run(self):
        """Основной цикл consumer"""
        logger.info("Starting orders consumer...")
        
        while self.running:
            try:
                # Получаем сообщение с таймаутом
                msg = self.consumer.poll(timeout=1.0)
                
                if msg is None:
                    continue
                
                if msg.error():
                    if msg.error().code() == KafkaError._PARTITION_EOF:
                        logger.debug("Reached end of partition")
                    else:
                        logger.error(f"Consumer error: {msg.error()}")
                    continue
                
                # Обрабатываем сообщение
                self._process_message(msg)
                
            except KeyboardInterrupt:
                logger.info("Received keyboard interrupt, shutting down...")
                break
            except Exception as e:
                logger.error(f"Unexpected error in consumer loop: {str(e)}")
                continue
        
        logger.info("Orders consumer stopped")
    
    def close(self):
        """Закрывает consumer и подключения"""
        if self.consumer:
            self.consumer.close()
            logger.info("Kafka consumer closed")
        
        if self.database_pool:
            self.database_pool.closeall()
            logger.info("Database connection pool closed")

def main():
    """Главная функция"""
    consumer = OrdersConsumer()
    
    try:
        consumer.run()
    finally:
        consumer.close()

if __name__ == "__main__":
    main()
