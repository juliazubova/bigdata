do $$
declare
	r text;
begin
	delete from stg.transactions where transaction_id = 'b7c94947c092bb79';
	select pg_sleep(300) into r;
end;
$$ LANGUAGE plpgsql;