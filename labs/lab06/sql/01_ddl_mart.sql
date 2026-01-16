create schema if not exists dm;

drop table if exists dm.kladr_obj;

create table dm.kladr_obj (
    kladr_id bigint not null,

    code text not null,
    parent_code text,

    obj_level int not null,
    obj_type text not null,

    name text not null,
    socr text,
    index text,
    ocatd text,
    status text,

    region_code text,
    district_code text,
    city_code text,
    region_kladr_id bigint,
    district_kladr_id bigint,
    city_kladr_id bigint,

    start_ts timestamp not null,
    end_ts timestamp not null default timestamp '9999-12-31 00:00:00',

    constraint pk_dm_kladr_obj primary key (kladr_id, start_ts),
    constraint check_dates check (start_ts <= end_ts)
);