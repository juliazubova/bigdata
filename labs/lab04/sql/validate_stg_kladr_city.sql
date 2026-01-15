-- Количество строк в обновленном справочнике совпадает с исходным справочником
select 'kladr' as src, count(*) from stg.kladr_raw
union all 
select 'kladr_city' as src, count(*) from stg.kladr_city;

-- Отсутствие дублей
select code, count(*)
from stg.kladr_city
group by 1
having count(*) > 1;

-- Код города правильно определяется
select code, name, socr, city_code, city_name
from stg.kladr_city
where lower(trim(socr)) in ('г','г.') and city_code is distinct from code;