begin;
explain analyze 
delete from stg.transactions where transaction_id = 'b7c94947c092bb79';
rollback;