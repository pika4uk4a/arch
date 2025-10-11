import json
import logging
import os
from typing import Dict, Any
from confluent_kafka import Producer
from confluent_kafka.error import KafkaError

logger = logging.getLogger(__name__)

class KafkaProducer:
    def __init__(self):
        self.producer = None
        self.kafka_config = {
            'bootstrap.servers': os.getenv('KAFKA_BOOTSTRAP_SERVERS', 'kafka:29092'),
            'client.id': 'orders-service-producer',
            'acks': 'all',  # Ждем подтверждения от всех реплик
            'retries': 3,
            'batch.size': 16384,
            'linger.ms': 10,
            'compression.type': 'gzip'
        }
        # Не создаем producer сразу, создадим лениво при первом использовании
    
    def _create_producer(self):
        """Создает Kafka producer"""
        try:
            self.producer = Producer(self.kafka_config)
            logger.info("Kafka producer created successfully")
        except Exception as e:
            logger.error(f"Failed to create Kafka producer: {str(e)}")
            self.producer = None
    
    def send_order_message(self, topic: str, order_data: Dict[str, Any]) -> bool:
        """
        Отправляет сообщение о заказе в Kafka
        
        Args:
            topic: Название топика Kafka
            order_data: Данные заказа для отправки
            
        Returns:
            bool: True если сообщение отправлено успешно, False иначе
        """
        if not self.producer:
            self._create_producer()
        
        if not self.producer:
            logger.error("Kafka producer is not available")
            return False
        
        try:
            # Сериализуем данные в JSON
            message_json = json.dumps(order_data, default=str, ensure_ascii=False)
            
            # Отправляем сообщение
            self.producer.produce(
                topic=topic,
                value=message_json.encode('utf-8'),
                key=str(order_data.get('order_id', '')).encode('utf-8'),
                callback=self._delivery_callback
            )
            
            # Ждем отправки всех сообщений
            self.producer.flush(timeout=10)
            
            logger.info(f"Order message sent to topic '{topic}' successfully")
            return True
            
        except Exception as e:
            logger.error(f"Failed to send order message to Kafka: {str(e)}")
            return False
    
    def _delivery_callback(self, err: KafkaError, msg):
        """Callback для обработки результата отправки сообщения"""
        if err is not None:
            logger.error(f"Message delivery failed: {err}")
        else:
            logger.info(f"Message delivered to {msg.topic()} [{msg.partition()}] at offset {msg.offset()}")
    
    def close(self):
        """Закрывает producer"""
        if self.producer:
            self.producer.flush()
            logger.info("Kafka producer closed")

# Глобальный экземпляр producer
kafka_producer = KafkaProducer()
