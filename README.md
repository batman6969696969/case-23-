# Manufacturing Management System (Case 23)

База данных PostgreSQL для мебельного производства: изделия и рецептуры (BOM), производственные
заказы, списание сырья, журнал брака, склады и закупки у поставщиков.

Автор: Нұрқасым Мирас, группа ПИИТ 25-1к. Дисциплина: «SQL мәліметтер базасы».
Преподаватель: Зұпар А.М.

## Бизнес-функции

1. **Рецептуры (BOM)**: `fn_set_bom()` задаёт расход сырья на одно изделие.
2. **Производственные заказы и списание сырья**: `fn_open_production_order()` открывает заказ,
   `fn_start_production_order()` проверяет сырьё на складе и списывает его (всё или ничего),
   `fn_complete_production_order()` фиксирует выпуск (годные и брак).
3. **Журнал брака**: `fn_register_quality_check()` и `fn_record_defect()`; триггер не даёт записать
   брака больше, чем в итоге выпуска.
4. **Закупки**: `fn_receive_purchase_order()` оприходует поставку на склад.

## Аналитика

Себестоимость единицы продукции, процент брака и денежные потери, структура брака по типам,
достаточность запасов сырья под плановые заказы (с учётом закупок в пути).

## Структура проекта

```
case23-manufacturing-management-system/
├── README.md
├── run_all.sql                  собирает базу и прогоняет демо-сценарий
├── docs/
│   ├── project_brief.md
│   ├── database_documentation.md
│   ├── final_report_outline.md
│   ├── erd.png / erd.dot
├── database/
│   ├── 01_create_tables.sql     схема mms, 17 таблиц, ключи, CHECK, индексы
│   ├── 02_insert_data.sql       тестовые данные
│   ├── 03_constraints.sql       доп. ограничения, индексы, функции, триггеры
│   └── 04_business_demo.sql     сценарий: 3 заказа проходят цикл, 4-й упирается в нехватку сырья
├── queries/
│   ├── 01_basic_queries.sql
│   ├── 02_filtering.sql
│   ├── 03_aggregation.sql
│   ├── 04_joins.sql
│   ├── 05_case_update_delete.sql
│   ├── 06_business_analysis.sql
│   ├── 07_transactions.sql      транзакции: BEGIN, COMMIT, ROLLBACK, SAVEPOINT, блокировки
│   ├── 08_optimization.sql      EXPLAIN / EXPLAIN ANALYZE, индексы
│   └── 09_security_backup.sql   роль только для чтения, GRANT / REVOKE, резервная копия
├── results/
│   ├── export_results.sql       сохраняет вывод запросов в query_results/
│   ├── query_results/
│   └── analysis_summary.md
└── presentation/
    └── presentation_outline.md
```

## Как запустить

1. В папке проекта выполните (введите пароль `postgres`):

   ```
   psql -U postgres -d postgres -f run_all.sql
   ```

   В Windows, если `psql` не найден, укажите полный путь:

   ```
   & "C:\Program Files\PostgreSQL\17\bin\psql.exe" -U postgres -d postgres -f run_all.sql
   ```

2. Запустите запросы (в pgAdmin: Query Tool > открыть файл > F5) (каждый файл начинается с `SET search_path TO mms;`):

   ```
   psql -U postgres -d postgres -f queries/06_business_analysis.sql
   ```

3. Сохраните все результаты для отчёта:

   ```
   psql -U postgres -d postgres -f results/export_results.sql
   ```

Скрипты создают отдельную схему `mms`, поэтому другие таблицы не затрагиваются. Повторный запуск
`run_all.sql` пересоздаёт схему с нуля. Все функции имеют `SET search_path = mms`, их можно вызывать
из любой сессии. Данные в запросах, которые что-то меняют (файл 05 и блок C2 файла 06), обёрнуты
в `BEGIN ... ROLLBACK`, база после них не меняется.
"# case-23-" 
