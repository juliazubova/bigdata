create schema if not exists stg;

-- transactions
drop table if exists stg.transactions;
create table stg.transactions (
  transaction_id text,
  "date" text,
  card text,
  client_id text,
  full_name text,
  phone text,
  passport text,
  address_code text,
  operation_type text,
  amount text,
  operation_result text,
  terminal_id text
) distributed randomly;

copy stg.transactions(transaction_id, date, card, client_id, full_name, phone, passport, address_code, operation_type, amount, operation_result, terminal_id)
from '/data/transactions/transactions.csv'
with (format csv, header true, delimiter ',', quote '"', encoding 'UTF8');
