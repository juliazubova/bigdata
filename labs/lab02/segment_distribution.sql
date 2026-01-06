select version();

select * from gp_segment_configuration;

drop table if exists public.rand_data;

create table public.rand_data (
	id int,
	rand_num decimal,
	rand_txt text
) distributed by (id);

insert into public.rand_data (id, rand_num, rand_txt)
select
	id,
	random() * 100,
	md5(random()::text)
from generate_series(1,1000) as id;

select * from public.rand_data

select gp_segment_id, count(*) from public.rand_data
group by gp_segment_id;
