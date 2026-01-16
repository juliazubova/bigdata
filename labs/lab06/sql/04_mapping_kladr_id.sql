create schema if not exists dm;
create schema if not exists stg;

create table if not exists dm.kladr_keymap (
  obj_type text not null,
  code text not null,
  kladr_id bigint not null default nextval('dm.kladr_keymap_seq'),
  constraint pk_dm_kladr_keymap primary key (obj_type, code)
);

insert into dm.kladr_keymap (obj_type, code)
select distinct s.obj_type, s.code_norm
from stg.kladr_new s
where s.obj_type is not null
  and s.code_norm is not null
  and not exists (
    select 1
    from dm.kladr_keymap k
    where k.obj_type = s.obj_type
      and k.code = s.code_norm
  );

insert into dm.kladr_keymap (obj_type, code)
select distinct 'kladr', s.region_code
from stg.kladr_new s
where s.region_code is not null
  and not exists (
    select 1 from dm.kladr_keymap k
    where k.obj_type = 'kladr'
      and k.code = s.region_code
  );

insert into dm.kladr_keymap (obj_type, code)
select distinct 'kladr', s.district_code
from stg.kladr_new s
where s.district_code is not null
  and not exists (
    select 1 from dm.kladr_keymap k
    where k.obj_type = 'kladr'
      and k.code = s.district_code
  );

insert into dm.kladr_keymap (obj_type, code)
select distinct 'kladr', s.city_code
from stg.kladr_new s
where s.city_code is not null
  and not exists (
    select 1 from dm.kladr_keymap k
    where k.obj_type = 'kladr'
      and k.code = s.city_code
  );

drop table if exists stg.kladr_new_keys;

create table stg.kladr_new_keys as
select
  s.code_norm,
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

  k_obj.kladr_id as kladr_id,
  k_reg.kladr_id as region_kladr_id,
  k_dis.kladr_id as district_kladr_id,
  k_city.kladr_id as city_kladr_id

from stg.kladr_new s

join dm.kladr_keymap k_obj
  on k_obj.obj_type = s.obj_type
 and k_obj.code = s.code_norm

left join dm.kladr_keymap k_reg
  on k_reg.obj_type = 'kladr'
 and k_reg.code = s.region_code

left join dm.kladr_keymap k_dis
  on k_dis.obj_type = 'kladr'
 and k_dis.code = s.district_code

left join dm.kladr_keymap k_city
  on k_city.obj_type = 'kladr'
 and k_city.code = s.city_code
distributed by (code_norm);