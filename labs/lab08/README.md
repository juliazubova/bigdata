# Лабораторная работа 8. Разработка ETL загрузки данных в GP с Python

**Цель**: создать полноценный ETL-процесс в Python.

**Задачи**:

- Изучить [сайт-источник](https://fias.nalog.ru/Frontend) данных формата КЛАДР 4.0.
- Реализовать python-скрипт, который:
  - подключается к GP;
  - загружает данные из нового источника в витрину КЛАДР, используя реализованную функцию из lab06.
- Реализовать скрипт сопоставления синтетического ключа (kladr_id) кодами города, района и региона для каждой записи в витрине.
- Реализовать скрипт загрузки инкремента витрины (добавление новых актуальных записей и удаление старых неактуальных записей при загрузке данных из новых источников).
- Объединить все скрипты в функцию.

**Критерий сдачи работы**:

- Python-скрипт корректно вставляет данные из нового источника.

## Выполнение работы

### Подготовка данных

Скачаны версии КЛАДР 4.0 с сайта ФИАС (формат DBF) и распакованы в папки с датой источника:

- `data/kladr_2025-09-02/`
- `data/kladr_2026-01-16/`

В каждой папке находятся исходные DBF-файлы (минимальный набор для загрузки):

- `KLADR.DBF`
- `STREET.DBF`
- `DOMA.DBF`

### Python-скрипт для ETL-процесса

Файл: `labs/lab08/scripts/load_tables.py`

Скрипт реализует ETL-процесс:

1) подключается к Greenplum;
2) загружает данные из DBF-файлов в raw-таблицы в GP;
3) вызывает функцию оркестрации из `lab06` для обновления витрины.

#### Подключение к GP

Для подключения используется библиотека `psycopg2`.

Пример подключения:

```python
import psycopg2

conn = psycopg2.connect(
    host="localhost",
    port=15432,
    dbname="postgres",
    user="gpadmin",
    password="gpadmin"
)
conn.set_client_encoding("UTF8")
```

#### Загрузка данных из DBF в raw-таблицы

Для чтения DBF используется библиотека `dbfread`.

Данные загружаются в таблицы:

* `stg.kladr_raw`
* `stg.street_raw`
* `stg.doma_raw`

Режим загрузки: truncate + copy (перед загрузкой raw-таблицы очищаются, затем заполняются данными из выбранного источника).

После загрузки raw-таблиц скрипт вызывает функцию оркестрации `dm.fn_load_kladr_obj` из `lab06`.

### Проверка работы

#### Запуск скрипта

![load_kladr](./screenshots/load_kladr.jpg)

#### Количество записей открылось на каждой загрузке

```sql
select
  date(start_ts) as load_date,
  obj_type as src,
  count(*) as started_cnt
from dm.kladr_obj
group by 1, 2
order by 1, 3;
```

![check01](./screenshots/check01.jpg)

#### Количество записей закрылось на инкрементной загрузке

```sql
select
  date(end_ts) as load_date,
  obj_type as src,
  count(*) as closed_cnt
from dm.kladr_obj
where date(end_ts) = date '2026-01-16'
group by 1, 2
order by 2;
```

![check02](./screenshots/check02.jpg)

#### Количество актуальных записей сейчас

```sql
select
  date(start_ts) as load_date,
  count(*) as active_cnt
from dm.kladr_obj
where end_ts = timestamp '9999-12-31 00:00:00'
group by 1
order by 2 desc;
```

![check03](./screenshots/check03.jpg)

#### Проверка целостности историчности

```sql
select
  (select count(*)
   from (
     select kladr_id
     from dm.kladr_obj
     where end_ts = timestamp '9999-12-31 00:00:00'
     group by kladr_id
     having count(*) > 1
   ) t
  ) as active_duplicates_cnt,

  (select count(*)
   from dm.kladr_obj
   where end_ts <= start_ts
  ) as bad_date_ranges_cnt;

```

![check04](./screenshots/check04.jpg)

**active_duplicates_cnt** показывает, есть ли объекты, у которых одновременно существует больше одной актуальной версии.

**bad_date_ranges_cnt** показывает количество строк, у которых нарушена логика временного интервала: end_ts <= start_ts.
