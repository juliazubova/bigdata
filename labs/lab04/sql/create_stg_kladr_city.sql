begin;

drop table if exists stg.kladr_city;

create table stg.kladr_city 
as
with 
-- CTE #1: промежуточный набор исходных данных
src as (
    select
        k.*,
        lpad(trim(k.code), 13, '0') as code_norm
    from stg.kladr_raw k
),
-- CTE #2: справочник городов
cities as (                                         
    select
        lpad(trim(code), 13, '0') as city_code,
        max(name) as city_name
    from stg.kladr_raw
    where lower(trim(socr)) in ('г', 'г.')
    group by city_code
),
-- CTE #3: вычисляем код города для текущей записи по иерархии кода
enriched as (                                       
    select
        s.*,
        case
            when lower(trim(s.socr)) in ('г','г.') then s.code_norm
            when substr(s.code_norm, 6, 3) <> '000' then substr(s.code_norm, 1, 8) || repeat('0', 5)
            else null
        end as city_code_calc
    from src s
)
select
    e.*,
    c.city_code,
    c.city_name
from enriched e
left join cities c
  on c.city_code = e.city_code_calc
distributed by (code);

commit;