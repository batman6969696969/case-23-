-- =====================================================================
-- 02_filtering.sql : WHERE, IN, BETWEEN, LIKE, IS NULL, AND/OR
-- =====================================================================
SET search_path TO mms;

-- 1. Изделия дороже 100
SELECT name, sale_price FROM products WHERE sale_price > 100 ORDER BY sale_price;

-- 2. Сырьё, цена которого от 1 до 10
SELECT name, unit_cost FROM materials WHERE unit_cost BETWEEN 1 AND 10 ORDER BY unit_cost;

-- 3. Сырьё двух поставщиков
SELECT name, supplier_id FROM materials WHERE supplier_id IN (1, 2) ORDER BY supplier_id, name;

-- 4. Поиск по части названия: изделия, в названии которых есть "Table" или "Chair"
SELECT name FROM products WHERE name LIKE '%Table%' OR name LIKE '%Chair%';

-- 5. Сотрудники, не привязанные к линии (IS NULL)
SELECT full_name, position FROM employees WHERE line_id IS NULL ORDER BY full_name;

-- 6. Только мастера линий
SELECT full_name, line_id FROM employees WHERE position = 'Line supervisor' ORDER BY line_id;

-- 7. Заказы со статусом "завершён" и плановым количеством не меньше 40
SELECT order_id, product_id, planned_qty, status
FROM production_orders
WHERE status = 'completed' AND planned_qty >= 40;

-- 8. Заказы, которые не завершены (NOT IN)
SELECT order_id, planned_qty, status
FROM production_orders
WHERE status NOT IN ('completed', 'cancelled');

-- 9. Сырьё, остаток которого на складе 1 ниже порога пополнения
SELECT m.name, i.quantity, m.reorder_level
FROM inventory i
JOIN materials m ON m.material_id = i.material_id
WHERE i.warehouse_id = 1 AND i.quantity < m.reorder_level;

-- 10. Записи о браке крупнее 2 штук
SELECT defect_id, order_id, defect_type, quantity
FROM defects
WHERE quantity > 2
ORDER BY quantity DESC;

-- 11. Движения склада за сегодня: только расход в производство
SELECT movement_id, material_id, quantity, reference_id
FROM stock_movements
WHERE movement_type = 'production_out' AND created_at::date = CURRENT_DATE
ORDER BY movement_id
LIMIT 5;
