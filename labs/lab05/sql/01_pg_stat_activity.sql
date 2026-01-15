select
	pid,
	state,
	query_start as duration, 
	query,
	waiting
from pg_stat_activity;