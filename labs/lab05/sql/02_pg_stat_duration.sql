select
	now() - query_start as duration,
	pid,
	state,
	query,
	waiting
from pg_stat_activity
where state != 'idle'
order by 1 desc;