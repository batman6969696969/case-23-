-- Собирает всю базу и прогоняет демо-сценарий. Запуск из корня проекта:
--   psql -U postgres -d postgres -f run_all.sql
\set ON_ERROR_STOP on
\echo '--- 01_create_tables.sql'
\i database/01_create_tables.sql
\echo '--- 02_insert_data.sql'
\i database/02_insert_data.sql
\echo '--- 03_constraints.sql'
\i database/03_constraints.sql
\echo '--- 04_business_demo.sql'
\i database/04_business_demo.sql
\echo 'Database schema "mms" is ready.'
