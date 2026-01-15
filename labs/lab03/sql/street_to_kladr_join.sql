select
  count(*) as streets_total,
  sum(case when k.code is not null then 1 else 0 end) as streets_with_parent
from stg.street_raw s
left join stg.kladr_raw k
  on k.code = left(s.code, 13);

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