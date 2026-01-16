begin;

with params as (
  select current_date as load_ts
)

-- 1) закрываем изменившиеся (есть в новом срезе, но данные отличаются)
update dm.kladr_obj d
set end_ts = (select load_ts from params)
where d.end_ts = timestamp '9999-12-31 00:00:00'
  and exists (
    select 1
    from stg.kladr_new_keys s
    where s.kladr_id = d.kladr_id
      and (
        d.code is distinct from s.code_norm or
        d.parent_code is distinct from s.parent_code or
        d.obj_level is distinct from s.obj_level or
        d.obj_type is distinct from s.obj_type or
        d.name is distinct from s.name or
        d.socr is distinct from s.socr or
        d.index is distinct from s."index" or
        d.ocatd is distinct from s.ocatd or
        d.status is distinct from s.status or
        d.region_code is distinct from s.region_code or
        d.district_code is distinct from s.district_code or
        d.city_code is distinct from s.city_code or
        d.region_kladr_id is distinct from s.region_kladr_id or
        d.district_kladr_id is distinct from s.district_kladr_id or
        d.city_kladr_id is distinct from s.city_kladr_id
      )
  );

with params as (
  select current_date as load_ts
)

-- закрываем исчезнувшие (в витрине были актуальные, а в новом срезе их нет)
update dm.kladr_obj d
set end_ts = (select load_ts from params)
where d.end_ts = timestamp '9999-12-31 00:00:00'
  and not exists (
    select 1
    from stg.kladr_new_keys s
    where s.kladr_id = d.kladr_id
  );

-- вставляем новые записи и новые версии изменившихся записей
with params as (
  select current_date as load_ts
)
insert into dm.kladr_obj (
    kladr_id,
    code,
    parent_code,
    obj_level,
    obj_type,
    name,
    socr,
    index,
    ocatd,
    status,
    region_code,
    district_code,
    city_code,
    region_kladr_id,
    district_kladr_id,
    city_kladr_id,
    start_ts,
    end_ts
)
select
    s.kladr_id,
    s.code_norm as code,
    s.parent_code,
    s.obj_level,
    s.obj_type,
    s.name,
    s.socr,
    s.index,
    s.ocatd,
    s.status,
    s.region_code,
    s.district_code,
    s.city_code,
    s.region_kladr_id,
    s.district_kladr_id,
    s.city_kladr_id,
    (select load_ts from params) as start_ts,
    timestamp '9999-12-31 00:00:00' as end_ts
from stg.kladr_new_keys s
where not exists (
    select 1
    from dm.kladr_obj d
    where d.kladr_id = s.kladr_id
      and d.end_ts = timestamp '9999-12-31 00:00:00'
);

commit;
