create schema if not exists stg;

-- ALTNAMES
drop table if exists stg.altnames_raw;
create table stg.altnames_raw (
  oldcode text,
  newcode text,
  level   text
) distributed randomly;

copy stg.altnames_raw (oldcode, newcode, level)
from '/data/ALTNAMES.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');

-- DOMA
drop table if exists stg.doma_raw;
create table stg.doma_raw (
  name   text,
  korp   text,
  socr   text,
  code   text,
  index  text,
  gninmb text,
  uno    text,
  ocatd  text
) distributed randomly;

copy stg.doma_raw (name, korp, socr, code, index, gninmb, uno, ocatd)
from '/data/DOMA.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');

-- KLADR
drop table if exists stg.kladr_raw;
create table stg.kladr_raw (
  name   text,
  socr   text,
  code   text,
  index  text,
  gninmb text,
  uno    text,
  ocatd  text,
  status text
) distributed randomly;

copy stg.kladr_raw (name, socr, code, index, gninmb, uno, ocatd, status)
from '/data/KLADR.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');

-- NAMEMAP
drop table if exists stg.namemap_raw;
create table stg.namemap_raw (
  code   text,
  name   text,
  shname text,
  scname text
) distributed randomly;

copy stg.namemap_raw (code, name, shname, scname)
from '/data/NAMEMAP.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');

-- STREET
drop table if exists stg.street_raw;
create table stg.street_raw (
  name   text,
  socr   text,
  code   text,
  index  text,
  gninmb text,
  uno    text,
  ocatd  text
) distributed randomly;

copy stg.street_raw (name, socr, code, index, gninmb, uno, ocatd)
from '/data/STREET.txt'
with (format csv, header true, delimiter ';', quote '"', escape '"', null '');
