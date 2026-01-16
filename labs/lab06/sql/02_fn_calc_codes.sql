create schema if not exists dm;

create or replace function dm.fn_region_code(p_code text)
returns text
language sql
immutable
returns null on null input
as $$
with x as (
  select substr(lpad(trim(p_code), 13, '0'), 1, 13) as code13
)
select
  case
    when nullif(trim(p_code), '') is null then null
    else substr(code13, 1, 2) || repeat('0', 11)
  end
from x;
$$;

create or replace function dm.fn_district_code(p_code text)
returns text
language sql
immutable
returns null on null input
as $$
with x as (
  select substr(lpad(trim(p_code), 13, '0'), 1, 13) as code13
)
select
  case
    when nullif(trim(p_code), '') is null then null
    when substr(code13, 3, 3) = '000' then null
    else substr(code13, 1, 5) || repeat('0', 8)
  end
from x;
$$;

create or replace function dm.fn_city_code(p_code text, p_socr text)
returns text
language sql
immutable
returns null on null input
as $$
with x as (
  select
    substr(lpad(trim(p_code), 13, '0'), 1, 13) as code13,
    lower(trim(p_socr)) as socr_norm
)
select
  case
    when socr_norm in ('г', 'г.') then code13
    when substr(code13, 6, 3) <> '000' then substr(code13, 1, 8) || repeat('0', 5)
    else null
  end
from x;
$$;