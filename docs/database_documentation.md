# Database documentation

Схема: `mms` (PostgreSQL). Суммы в условных единицах.

## Таблицы

| Таблица | Назначение | Ключевые столбцы |
|---------|-----------|------------------|
| product_categories | Группы изделий | category_id, name |
| products | Каталог изделий | product_id, sku, category_id, sale_price, labor_cost_per_unit |
| suppliers | Поставщики сырья | supplier_id, name, phone, email |
| materials | Сырьё | material_id, unit, unit_cost, supplier_id, reorder_level |
| production_lines | Производственные линии | line_id, name, capacity_per_shift |
| employees | Сотрудники (мастера, контролёры) | employee_id, position, line_id (NULL = без линии) |
| warehouses | Склады | warehouse_id, name, location |
| bills_of_materials | Рецептура: расход сырья на изделие | product_id, material_id (уникальная пара), quantity_per_unit |
| production_orders | Производственные заказы | order_id, product_id, line_id, supervisor_id, planned_qty, status |
| material_usage | Фактическое списание сырья под заказ | order_id, material_id, quantity_used, unit_cost_at_use |
| production_results | Итог выпуска (одна запись на заказ) | order_id, good_qty, defect_qty |
| quality_checks | Проверки качества | order_id, inspector_id, sample_size, passed |
| defects | Журнал брака по типам | check_id, order_id, defect_type, quantity |
| inventory | Текущие остатки сырья по складам | warehouse_id, material_id, quantity |
| stock_movements | Журнал движений склада | warehouse_id, material_id, movement_type, quantity |
| purchase_orders | Заказы поставщикам | po_id, supplier_id, warehouse_id, status |
| purchase_order_items | Позиции заказа поставщику | po_id, material_id, quantity, unit_price |

## Связи

- product_categories 1:N products; suppliers 1:N materials
- products N:M materials через bills_of_materials
- products 1:N production_orders; production_lines 1:N production_orders; employees 1:N production_orders (мастер)
- production_orders 1:N material_usage; production_orders 1:1 production_results
- production_orders 1:N quality_checks; quality_checks 1:N defects
- warehouses N:M materials через inventory; stock_movements фиксирует каждое изменение остатка
- suppliers 1:N purchase_orders; purchase_orders 1:N purchase_order_items

См. `erd.png`.

## Ограничения

- Цены, количества и нормы расхода неотрицательны; `inventory.quantity >= 0` (CHECK).
- Статус заказа: planned, in_progress, completed, cancelled; статус закупки: ordered, received, cancelled.
- Типы движений склада: purchase_in, production_out, adjustment.
- `chk_orders_dates`: завершение не раньше запуска; `chk_results_total`: итог выпуска не пустой.
- Уникальность: sku, названия сырья и поставщиков, пара (изделие, сырьё) в рецептуре, итог на заказ.

## Функции

| Функция | Описание |
|---------|----------|
| `fn_set_bom(product, material, qty)` | Добавляет или обновляет норму расхода (UPSERT) |
| `fn_open_production_order(product, line, supervisor, qty)` | Открывает заказ; запрещено без рецептуры |
| `fn_start_production_order(order, warehouse)` | Проверяет сырьё и списывает его; при нехватке выбрасывает ошибку со списком недостающего |
| `fn_complete_production_order(order, good, defect)` | Фиксирует выпуск, закрывает заказ |
| `fn_register_quality_check(...)`, `fn_record_defect(...)` | Проверка качества и запись брака по типу |
| `fn_receive_purchase_order(po)` | Оприходует закупку, увеличивает остатки |

Все функции созданы с `SET search_path = mms`.

## Триггеры

| Триггер | Таблица / событие | Что делает |
|---------|-------------------|-----------|
| trg_orders_status_flow | production_orders, BEFORE UPDATE OF status | Разрешает только переходы planned → in_progress → completed и отмену до завершения |
| trg_defects_within_result | defects, AFTER INSERT | Не даёт записать в журнал брака больше, чем в итоге выпуска |

## Представления (создаются в 06_business_analysis.sql)

- `v_order_cost`: себестоимость по заказам (материалы + труд, делённые на годные изделия)
- `v_product_unit_cost`: себестоимость единицы и маржа по изделиям
- `v_defect_rate`, `v_defect_by_type`, `v_defect_loss`: процент, структура и потери от брака
- `v_material_sufficiency`: баланс сырья под плановые заказы, без закупок и с ними
