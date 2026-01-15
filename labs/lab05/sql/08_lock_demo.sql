do $$
declare
	r text;
begin
	delete from stg.transactions where transaction_id = '556b8d3b67d023d5';
end;
$$ LANGUAGE plpgsql;