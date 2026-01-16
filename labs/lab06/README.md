# Лабораторная работа 6. Оценка производительности и функции расчета витрины КЛАДР

**Цель**: оценить производительность запросов и создать функции расчёта витрины.

**Задачи**:

- Реализовать скрипт создания витрины, учесть историчность данных (поля start_dt и end_dt).
- Реализовать скрипт получения кодов города, района и региона для каждой записи витрины.
- Реализовать скрипт сопоставления синтетического ключа (kladr_id) кодами города, района и региона для каждой записи в витрине.
- Реализовать скрипт загрузки инкремента витрины (добавление новых актуальных записей и удаление старых неактуальных записей при загрузке данных из новых источников).
- Объединить все скрипты в функцию.

**Критерий сдачи работы**:

- Целевая витрина заполнена корректными данными.
- Коды и kladr_id региона, района и города для каждой записи в витрине заполнено правильно.
- Функция успешно загружает инкремент в витрину.

## Выполнение работы

### Структура данных:

* исходные таблицы: `stg.kladr_raw`, `stg.street_raw`, `stg.doma_raw`
* staging: `stg.kladr_new`, `stg.kladr_new_keys`
* витрина: `dm.kladr_obj`
* mapping: `dm.kladr_keymap`
* функции расчета кодов: `dm.fn_region_code`, `dm.fn_district_code`, `dm.fn_city_code`
* функция загрузки: `dm.fn_load_kladr_obj`

### Запуск

DDL (нужно запустить один раз):

* `01_ddl_mart.sql`
* `02_fn_calc_codes.sql`
* `07_fn_load_kladr_obj.sql`

Загрузка витрины:

```sql
SELECT dm.fn_load_kladr_obj(now()::timestamp);
```

### Создание витрины

Файл: `01_ddl_mart.sql`

```sql
create table dm.kladr_obj (
    kladr_id bigint not null,

    code text not null,
    parent_code text,

    obj_level int not null,
    obj_type text not null,

    name text not null,
    socr text,
    index text,
    ocatd text,
    status text,

    region_code text,
    district_code text,
    city_code text,
    region_kladr_id bigint,
    district_kladr_id bigint,
    city_kladr_id bigint,

    start_ts timestamp not null,
    end_ts timestamp not null default timestamp '9999-12-31 00:00:00',

    constraint pk_dm_kladr_obj primary key (kladr_id, start_ts),
    constraint check_dates check (start_ts <= end_ts)
);
```

### Получение кодов города/района/региона

Файл: `02_fn_calc_codes.sql`

Пример функции для получения кода региона:

```sql
create or replace function dm.fn_region_code(p_code text)
returns text
language sql
immutable
returns null on null input
as $$
with x as (
  select substr(lpad(trim(p_code), 13, '0'), 1, 13) as code13
)
select
  case
    when nullif(trim(p_code), '') is null then null
    else substr(code13, 1, 2) || repeat('0', 11)
  end
from x;
$$;
```

### Staging (промежуточный слой)

Файл: `03_prepare_staging.sql`

Данные из исходных таблиц (`kladr_raw`, `street_raw`, `doma_raw`) приводятся к единому формату и подготавливаются к загрузке в витрину.

В таблице `stg.kladr_new` собираются объекты: нормализуются коды, вычисляются `parent_code` и коды уровней (`region_code`, `district_code`, `city_code`). Это нужно, чтобы дальше корректно назначить синтетические ключи kladr_id и выполнить загрузку витрины одним стабильным набором данных.

### Mapping (сопоставление ключей)

Файл: `04_mapping_kladr_id.sql`

Для каждого объекта из `stg.kladr_new` назначается синтетический ключ `kladr_id`. Для этого используется таблица соответствий `dm.kladr_keymap`, где хранится связь между (`obj_type`, `code_norm`) и `kladr_id`: новые объекты получают новый `kladr_id`, а уже встречавшиеся тот же самый.

Затем формируется таблица `stg.kladr_new_keys`, в которой для каждой записи заполнены `kladr_id`, а также `region_kladr_id`, `district_kladr_id`, `city_kladr_id` — идентификаторы родительских уровней, полученные по кодам region_code/district_code/city_code.

### Загрузка витрины

Полная: `05_full_load.sql`

Инкрементальная: `06_increment_load.sql`

Подготовленные данные из `stg.kladr_new_keys` переносятся в целевую таблицу `dm.kladr_obj`.

При первичной загрузке (full load) все записи вставляются как актуальные версии.

При инкрементной загрузке витрина обновляется следующим образом:

* для изменившихся или исчезнувших объектов закрывается текущая актуальная версия (обновляется `end_ts`),
* для новых и изменившихся объектов добавляется новая версия с новым `start_ts` и `end_ts = '9999-12-31'`.

Данный подход позволяет хранить историю изменений и поддерживать витрину в актуальном состоянии при поступлении новых данных из источников.

### Единая функция загрузки витрины (оркестрация)

Файл: `07_fn_load_kladr_obj.sql`

На последнем этапе все шаги расчета витрины объединены в одну функцию `dm.fn_load_kladr_obj(p_load_ts timestamp)`, которая выполняет полный цикл обновления одним вызовом.

Функция последовательно:

* запускает подготовку промежуточного слоя (staging),
* выполняет сопоставление синтетических ключей (kladr_id),
* загружает данные в витрину — либо полным пересчётом при первой загрузке, либо инкрементно с учётом историчности.

Такой подход упрощает запуск процесса и гарантирует единый сценарий обновления витрины при поступлении новых данных из источников.

### Проверки качества загрузки

#### Налчие данных, отсутствие NULL в ключевых полях

```sql
select
  count(*) as total_rows,
  count(*) filter (where end_ts = timestamp '9999-12-31 00:00:00') as active_rows,
  count(*) filter (where kladr_id is null) as kladr_id_nulls,
  count(*) filter (where code is null) as code_nulls
from dm.kladr_obj;
```

