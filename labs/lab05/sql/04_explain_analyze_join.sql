explain analyze
select * from stg.kladr_raw k
join stg.street_raw s on 1=1
and k.ocatd = s.ocatd;