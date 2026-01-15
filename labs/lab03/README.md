# Лабораторная работа 3. Анализ структуры КЛАДР и проектирование витрины

**Цель**: изучить структуру классификатора адресов и разработать модель целевой витрины.

**Задачи**:

- Загрузка данных [KLADR.zip](https://files.sberdisk.ru/s/lmUibMFetFPD0P6)
- Исследование исходных данных КЛАДР
- Изучение иерархии объектов
- Проектирование структуры целевой витрины КЛАДР

**Критерий сдачи работы**:

- Проект структуры целевой витрины КЛАДР

## Выполнение работы

### Загрузка данных

Исходные файлы КЛАДР (`ALTNAMES.txt`, `DOMA.txt`, `KLADR.txt`, `NAMEMAP.txt`, `STREET.txt`) распакованы из архива `KLADR.zip` и размещены на хост-машине в каталоге:

```bash
./data/kladr/
```

В файле `docker-compose.yml` добавлен volume для доступа к файлам:

```bash
services:
  greenplum:
    image: lyasper/greenplum:6
    container_name: greenplum
    restart: unless-stopped
    ports:
      - "15432:5432"
    volumes:
      - ../data/kladr:/data:ro
```

В файле `load_kladr_stg.sql` реализовано создание таблиц и загрузка данных. Пример кода для таблицы ALTNAMES:

```sql
create schema if not exists stg;

-- ALTNAMES
drop table if exists stg.altnames_raw;
create table stg.altnames_raw (
  oldcode text,
  newcode text,
  level   text
) distributed randomly;

copy stg.altnames_raw (oldcode, newcode, level)
from '/data/ALTNAMES.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');
```

Проверка загрузки данных:

```sql
select 'altnames' as t, count(*) from stg.altnames_raw
union all select 'doma', count(*) from stg.doma_raw
union all select 'kladr', count(*) from stg.kladr_raw
union all select 'namemap', count(*) from stg.namemap_raw
union all select 'street', count(*) from stg.street_raw;
```

![Проверка количества записей после загрузки данных](./screenshots/load_check_row_counts.jpg)

### Исследование исходных данных КЛАДР

- KLADR — содержит объекты c 1-го по 4-й уровень классификации (регионы; районы (улусы); города, посёлки городского типа, сельсоветы; сельские населённые пункты).
- STREET — содержит объекты 5-го уровня классификации (улицы городов и населённых пунктов).
- DOMA — содержит объекты 6-го уровня классификации (номера домов, улиц, городов и населённых пунктов).
- NAMEMAP — содержит объекты с краткими наименованиями типов адресных объектов.
- ALTNAMES — содержит сведения о соответствии кодов записей со старыми и новыми наименованиями адресных объектов, а также сведения о соответствии кодов адресных объектов до и после их переподчинения.

**Код КЛАДР** выглядит как **СС+РРР+ГГГ+ППП+УУУУ+ДДДД**, где:

- **СС** – код субъекта Российской Федерации (региона);
- **РРР** – код района;
- **ГГГ** – код города (код сельского поселения);
- **ППП** – код населенного пункта;
- **УУУУ** – код улицы, планировочной единицы территории;
- **ДДДД** – код дома.

Анализ длины поля `CODE`

```sql
select src, code_len, cnt
from (
  select 'kladr' as src, length(code) as code_len, count(*) as cnt
  from stg.kladr_raw
  group by length(code)

  union all

  select 'street' as src, length(code) as code_len, count(*) as cnt
  from stg.street_raw
  group by length(code)

  union all

  select 'doma' as src, length(code) as code_len, count(*) as cnt
  from stg.doma_raw
  group by length(code)
) t
order by src, code_len;
```

![code_length_distribution](./screenshots/code_length_distribution.jpg)

### Изучение иерархии объектов

#### Связь между таблицами KLADR и STREET

Правило: KLADR.CODE = left(STREET.CODE, 13) – родительский объект для улицы определяется по префиксу кода.

Проверка количества улиц, у которых найден родитель в KLADR.

```sql
select
  count(*) as streets_total,
  sum(case when k.code is not null then 1 else 0 end) as streets_with_parent
from stg.street_raw s
left join stg.kladr_raw k
  on k.code = left(s.code, 13);
```

```sql
select
  s.code as street_code,
  s.name as street_name,
  s.socr as street_type,
  k.code as kladr_code,
  k.name as kladr_name,
  k.socr as kladr_type
from stg.street_raw s
join stg.kladr_raw k
  on k.code = left(s.code, 13)
limit 10;
```

![street_to_kladr_join](./screenshots/street_to_kladr_join.jpg)

#### Связь между таблицами STREET и DOMA

Правило: STREET.CODE = left(DOMA.CODE, 17) – родительская улица для дома определяется по префиксу кода.

Проверка количества домов, у которых найдена улица.

```sql
select
  count(*) as houses_total,
  sum(case when s.code is not null then 1 else 0 end) as houses_with_street
from stg.doma_raw d
left join stg.street_raw s
  on s.code = left(d.code, 17);
```

```sql
select
  d.code as house_code,
  d.name as house_name,
  s.code as street_code,
  s.name as street_name,
  s.socr as street_type
from stg.doma_raw d
join stg.street_raw s
  on s.code = left(d.code, 17)
limit 10;
```

![doma_to_street_join](./screenshots/doma_to_street_join.jpg)

### Проектирование структуры целевой витрины КЛАДР

#### Схемы:

- stg — слой загрузки исходных данных
- dm — целевой слой витрины

#### Концепция витрины:

1 строка = 1 адресный объект любого уровня (объекты из `KLADR`, улицы из `STREET`, дома из `DOMA`).

#### Основная таблица витрины:

dm.kladr_obj — справочник адресных объектов.

Атрибуты:

- kladr_id — синтетический ключ записи витрины;
- code — бизнес-ключ (иерархический код объекта из источника).
- parent_code — код родительского объекта (STREET = left(code,13), для DOMA = left(code,17));
- obj_level — уровень объекта (например: 1–4 — KLADR, 5 — STREET, 6 — DOMA);
- obj_type — тип объекта (регион/район/город/нас. пункт/улица/дом);
- name, socr — наименование и сокращение типа;
- postal_index, ocatd, status — служебные атрибуты из источника;
- region_code, district_code, city_code — коды региона/района/города для каждой записи витрины.

#### DDL целевой витрины:

```sql
create schema if not exists dm;

create table dm.kladr_obj (
    kladr_id bigserial primary key,
    code text not null,
    parent_code text,
    obj_level int not null,
    obj_type text,

    name text not null,
    socr text,
    postal_index text,
    ocatd text,
    status text,

    region_code text,
    district_code text,
    city_code text,
    region_kladr_id bigint,
    district_kladr_id bigint,
    city_kladr_id bigint
) distributed by (kladr_id);
```
