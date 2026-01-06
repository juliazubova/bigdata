# Лабораторная работа 2. Развёртывание Greenplum и работа с сегментацией данных

**Цель**: поднять экземпляр Greenplum в Docker, подключиться к нему и изучить хранение данных.

**Задачи**:

- Развёртывание GreenPlum в Docker
- Настроить подключение через DBeaver
- Провести анализ распределения данных по сегментам кластера

**Критерий сдачи работы**:

- Успешное подключение к GP
- Понимание содержания и результата выполненного запроса

## Подключение к образу GreenPlum в Docker через DBeaver

**Требования к установке**

- Docker Desktop
- DBeaver

**Запуск Greenplum в Docker**

Расположение файла docker-compose: docker/docker-compose.yml

```bash
docker compose -f docker/docker-compose.yml up -d
```

**Создание подключения через DBeaver**

![Параметры соединения](./dbeaver-connection-settings.jpg)

![Успешное подключение](./dbeaver-test-connection.jpg)
