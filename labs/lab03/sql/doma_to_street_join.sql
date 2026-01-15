select
  count(*) as houses_total,
  sum(case when s.code is not null then 1 else 0 end) as houses_with_street
from stg.doma_raw d
left join stg.street_raw s
  on s.code = left(d.code, 17);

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