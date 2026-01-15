create schema if not exists dm;

create table dm.kladr_obj (
    kladr_id bigserial primary key,
    code text not null,
    parent_code text,
    obj_level int not null,
    obj_type text,

    name text not null,
    socr text,
    postal_index text,
    ocatd text,
    status text,

    region_code text,
    district_code text,
    city_code text,
    region_kladr_id bigint,
    district_kladr_id bigint,
    city_kladr_id bigint
) distributed by (kladr_id);