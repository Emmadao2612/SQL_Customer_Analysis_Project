-- Load the database in the following order:
-- Create the database in PostgreSQL and use PSQL tool to upload the data file
-- Connect to the database and run the following SQL commands to verify the data if is loaded correctly


SELECT 'customer' AS tbl, COUNT(*) FROM public.customer
UNION ALL SELECT 'sales',    COUNT(*) FROM public.sales
UNION ALL SELECT 'product',  COUNT(*) FROM public.product
UNION ALL SELECT 'store',    COUNT(*) FROM public.store
UNION ALL SELECT 'date',     COUNT(*) FROM public.date
UNION ALL SELECT 'currencyexchange', COUNT(*) FROM public.currencyexchange;

/*
"store"	74
"product"	2517
"date"	3653
"currencyexchange"	91325
"customer"	104990
"sales"	199873
*/