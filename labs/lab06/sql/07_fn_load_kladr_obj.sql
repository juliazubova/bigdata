create schema if not exists dm;
create schema if not exists stg;

create or replace function dm.fn_load_kladr_obj(p_load_ts timestamp)
returns void
language plpgsql
as $$
declare
  v_is_empty boolean;
  v_open_end constant timestamp := timestamp '9999-12-31 00:00:00';
begin
  if p_load_ts is null then
    raise exception 'p_load_ts must not be null';
  end if;

  -- 1) staging (stg.kladr_new)
  truncate table stg.kladr_new;

  insert into stg.kladr_new (
    code_norm, parent_code, obj_level, obj_type, name, socr, index, ocatd, status, region_code, district_code, city_code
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
        when w.obj_type = 'doma'   then w.parent_code_pre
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

  analyze stg.kladr_new;

  -- 2) mapping (dm.kladr_keymap, stg.kladr_new_keys)
  -- 2.1) добавить новые объекты (сам объект строки витрины)
  insert into dm.kladr_keymap (obj_type, code)
  select distinct s.obj_type, s.code_norm
  from stg.kladr_new s
  where not exists (
    select 1
    from dm.kladr_keymap k
    where k.obj_type = s.obj_type
      and k.code = s.code_norm
  );

  -- 2.2) гарантировать ключи уровней region/district/city
  insert into dm.kladr_keymap (obj_type, code)
  select distinct 'kladr', s.region_code
  from stg.kladr_new s
  where s.region_code is not null
    and not exists (
      select 1 from dm.kladr_keymap k
      where k.obj_type = 'kladr' and k.code = s.region_code
    );

  insert into dm.kladr_keymap (obj_type, code)
  select distinct 'kladr', s.district_code
  from stg.kladr_new s
  where s.district_code is not null
    and not exists (
      select 1 from dm.kladr_keymap k
      where k.obj_type = 'kladr' and k.code = s.district_code
    );

  insert into dm.kladr_keymap (obj_type, code)
  select distinct 'kladr', s.city_code
  from stg.kladr_new s
  where s.city_code is not null
    and not exists (
      select 1 from dm.kladr_keymap k
      where k.obj_type = 'kladr' and k.code = s.city_code
    );

  analyze dm.kladr_keymap;

  -- 2.3) сформировать stg.kladr_new_keys
  truncate table stg.kladr_new_keys;

  insert into stg.kladr_new_keys (
    kladr_id,
    code_norm, parent_code,
    obj_level, obj_type,
    name, socr, "index", ocatd, status,
    region_code, district_code, city_code,
    region_kladr_id, district_kladr_id, city_kladr_id
  )
  select
    k_obj.kladr_id,
    s.code_norm,
    s.parent_code,
    s.obj_level,
    s.obj_type,
    s.name,
    s.socr,
    s."index",
    s.ocatd,
    s.status,
    s.region_code,
    s.district_code,
    s.city_code,
    k_reg.kladr_id,
    k_dis.kladr_id,
    k_city.kladr_id
  from stg.kladr_new s
  join dm.kladr_keymap k_obj
    on k_obj.obj_type = s.obj_type
   and k_obj.code     = s.code_norm
  left join dm.kladr_keymap k_reg
    on k_reg.obj_type = 'kladr'
   and k_reg.code     = s.region_code
  left join dm.kladr_keymap k_dis
    on k_dis.obj_type = 'kladr'
   and k_dis.code     = s.district_code
  left join dm.kladr_keymap k_city
    on k_city.obj_type = 'kladr'
   and k_city.code     = s.city_code;

  analyze stg.kladr_new_keys;

  -- 3) full load или increment load
  select not exists (select 1 from dm.kladr_obj limit 1) into v_is_empty;

  if v_is_empty then
    -- full load
    insert into dm.kladr_obj (
      kladr_id,
      code, parent_code,
      obj_level, obj_type,
      name, socr, index, ocatd, status,
      region_code, district_code, city_code,
      region_kladr_id, district_kladr_id, city_kladr_id,
      start_ts, end_ts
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
      p_load_ts as start_ts,
      v_open_end as end_ts
    from stg.kladr_new_keys s;

  else
    -- increment load 
    update dm.kladr_obj d
    set end_ts = p_load_ts
    where d.end_ts = v_open_end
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

    update dm.kladr_obj d
    set end_ts = p_load_ts
    where d.end_ts = v_open_end
      and not exists (
        select 1
        from stg.kladr_new_keys s
        where s.kladr_id = d.kladr_id
      );

    insert into dm.kladr_obj (
      kladr_id,
      code, parent_code,
      obj_level, obj_type,
      name, socr, "index", ocatd, status,
      region_code, district_code, city_code,
      region_kladr_id, district_kladr_id, city_kladr_id,
      start_ts, end_ts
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
      p_load_ts as start_ts,
      v_open_end as end_ts
    from stg.kladr_new_keys s
    where not exists (
      select 1
      from dm.kladr_obj d
      where d.kladr_id = s.kladr_id
        and d.end_ts = v_open_end
    );
  end if;

  analyze dm.kladr_obj;
end;
$$;
