begin;

truncate table dm.kladr_obj;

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
    current_timestamp as start_ts,
    timestamp '9999-12-31 00:00:00' as end_ts
from stg.kladr_new_keys s;

commit;
