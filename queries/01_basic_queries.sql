-- =====================================================================
-- 01_basic_queries.sql : SELECT, алиасы, ORDER BY, LIMIT, DISTINCT
-- =====================================================================
SET search_path TO mms;

-- 1. Все изделия
SELECT * FROM products;

-- 2. Выбранные столбцы с алиасами, сначала самые дорогие
SELECT name AS product, sku, sale_price AS price
FROM products
ORDER BY sale_price DESC;

-- 3. Два самых дорогих изделия
SELECT name, sale_price
FROM products
ORDER BY sale_price DESC
LIMIT 2;

-- 4. Должности сотрудников (без повторов)
SELECT DISTINCT position
FROM employees
ORDER BY position;

-- 5. Сырьё с единицей измерения и ценой, по алфавиту
SELECT name AS material, unit, unit_cost
FROM materials
ORDER BY name;

-- 6. Склады предприятия
SELECT warehouse_id, name, location
FROM warehouses
ORDER BY name;

-- 7. Вычисляемый столбец: цена продажи минус труд на единицу
SELECT name,
       sale_price,
       labor_cost_per_unit,
       sale_price - labor_cost_per_unit AS price_after_labor
FROM products
ORDER BY name;

-- 8. Количество строк в каждой таблице (быстрая проверка данных)
SELECT 'product_categories' AS table_name, COUNT(*) AS rows_count FROM product_categories
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'suppliers',            COUNT(*) FROM suppliers
UNION ALL SELECT 'materials',            COUNT(*) FROM materials
UNION ALL SELECT 'production_lines',     COUNT(*) FROM production_lines
UNION ALL SELECT 'employees',            COUNT(*) FROM employees
UNION ALL SELECT 'warehouses',           COUNT(*) FROM warehouses
UNION ALL SELECT 'bills_of_materials',   COUNT(*) FROM bills_of_materials
UNION ALL SELECT 'production_orders',    COUNT(*) FROM production_orders
UNION ALL SELECT 'material_usage',       COUNT(*) FROM material_usage
UNION ALL SELECT 'production_results',   COUNT(*) FROM production_results
UNION ALL SELECT 'quality_checks',       COUNT(*) FROM quality_checks
UNION ALL SELECT 'defects',              COUNT(*) FROM defects
UNION ALL SELECT 'inventory',            COUNT(*) FROM inventory
UNION ALL SELECT 'stock_movements',      COUNT(*) FROM stock_movements
UNION ALL SELECT 'purchase_orders',      COUNT(*) FROM purchase_orders
UNION ALL SELECT 'purchase_order_items', COUNT(*) FROM purchase_order_items
ORDER BY table_name;
