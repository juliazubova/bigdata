create schema if not exists stg;

drop table if exists stg.kladr_new;

create table stg.kladr_new (
    code_norm text not null,
    parent_code text,

    obj_level int  not null,
    obj_type text not null,

    name text not null,
    socr text,
    index text,
    ocatd text,
    status text,

    region_code text,
    district_code text,
    city_code text
)
distributed by (code_norm);

insert into stg.kladr_new (
    code_norm, 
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
    city_code
)
with
src_kladr as (
    select
        substr(lpad(trim(k.code), 13, '0'), 1, 13) as code_norm,
        substr(lpad(trim(k.code), 13, '0'), 1, 13) as code13,
        null::text as parent_code_pre,
        case
            when substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 3, 3) = '000'
             and substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 6, 3) = '000'
             and substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 9, 5) = '00000'
                then 1
            when substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 3, 3) <> '000'
             and substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 6, 3) = '000'
             and substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 9, 5) = '00000'
                then 2
            when substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 6, 3) <> '000'
             and substr(substr(lpad(trim(k.code), 13, '0'), 1, 13), 9, 5) = '00000'
                then 3
            else 4
        end as obj_level,
        'kladr'::text as obj_type,
        k.name,
        k.socr,
        k.index,
        k.ocatd,
        k.status
    from stg.kladr_raw k
    where k.code is not null
      and nullif(trim(k.code), '') is not null
      and k.name is not null
      and nullif(trim(k.name), '') is not null
),

src_street as (
    select
        substr(lpad(trim(s.code), 17, '0'), 1, 17) as code_norm,
        substr(substr(lpad(trim(s.code), 17, '0'), 1, 17), 1, 13) as code13,
        substr(substr(lpad(trim(s.code), 17, '0'), 1, 17), 1, 13) as parent_code_pre,
        5 as obj_level,
        'street'::text as obj_type,
        s.name,
        s.socr,
        s.index,
        s.ocatd,
        null::text as status
    from stg.street_raw s
    where s.code is not null
      and nullif(trim(s.code), '') is not null
      and s.name is not null
      and nullif(trim(s.name), '') is not null
),

src_doma as (
    select
        substr(lpad(trim(d.code), 19, '0'), 1, 19) as code_norm,
        substr(substr(lpad(trim(d.code), 19, '0'), 1, 19), 1, 13) as code13,
        substr(substr(lpad(trim(d.code), 19, '0'), 1, 19), 1, 17) as parent_code_pre,
        6 as obj_level,
        'doma'::text as obj_type,
        concat_ws(' ', nullif(trim(d.name), ''), nullif(trim(d.korp), '')) as name,
        d.socr,
        d.index,
        d.ocatd,
        null::text as status
    from stg.doma_raw d
    where d.code is not null
      and nullif(trim(d.code), '') is not null
      and d.name is not null
      and nullif(trim(d.name), '') is not null
),

all_src as (
    select * from src_kladr
    union all
    select * from src_street
    union all
    select * from src_doma
),

with_levels as (
    select
        a.*,
        dm.fn_region_code(a.code13) as region_code,
        dm.fn_district_code(a.code13) as district_code,
        dm.fn_city_code(a.code13, a.socr) as city_code
    from all_src a
),

finalized as (
    select
        w.*,
        case
            when w.obj_type = 'street' then w.parent_code_pre
            when w.obj_type = 'doma' then w.parent_code_pre
            when w.obj_type = 'kladr' then
                case
                    when w.obj_level = 1 then null
                    when w.obj_level = 2 then w.region_code
                    when w.obj_level = 3 then coalesce(w.district_code, w.region_code)
                    else coalesce(w.city_code, w.district_code, w.region_code)
                end
            else w.parent_code_pre
        end as parent_code
    from with_levels w
)
select
    f.code_norm,
    f.parent_code,
    f.obj_level,
    f.obj_type,
    f.name,
    f.socr,
    f.index,
    f.ocatd,
    f.status,
    f.region_code,
    f.district_code,
    f.city_code
from finalized f;
