-- Сохраняет вывод каждого файла запросов в results/query_results/*.txt
-- Запуск из корня проекта (после run_all.sql):
--   psql -U postgres -d postgres -f results/export_results.sql
\o results/query_results/01_basic_queries.txt
\i queries/01_basic_queries.sql
\o results/query_results/02_filtering.txt
\i queries/02_filtering.sql
\o results/query_results/03_aggregation.txt
\i queries/03_aggregation.sql
\o results/query_results/04_joins.txt
\i queries/04_joins.sql
\o results/query_results/05_case_update_delete.txt
\i queries/05_case_update_delete.sql
\o results/query_results/06_business_analysis.txt
\i queries/06_business_analysis.sql
\o
\echo 'Results saved to results/query_results/'
