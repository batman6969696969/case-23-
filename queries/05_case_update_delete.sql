-- =====================================================================
-- 05_case_update_delete.sql : CASE, UPDATE, DELETE и демонстрация триггеров
-- Всё, что меняет данные, обёрнуто в BEGIN ... ROLLBACK, поэтому после
-- выполнения файла база остаётся прежней.
-- =====================================================================
SET search_path TO mms;

-- ---------------------------------------------------------------------
-- ЧАСТЬ 1. CASE (только чтение)
-- ---------------------------------------------------------------------

-- 1. Ценовая группа изделия
SELECT name, sale_price,
       CASE WHEN sale_price < 100 THEN 'Budget'
            WHEN sale_price < 300 THEN 'Standard'
            ELSE 'Premium' END AS price_tier
FROM products
ORDER BY sale_price;

-- 2. Оценка качества заказа по проценту брака
SELECT order_id, good_qty, defect_qty,
       ROUND(100.0 * defect_qty / (good_qty + defect_qty), 2) AS defect_pct,
       CASE WHEN 100.0 * defect_qty / (good_qty + defect_qty) < 5  THEN 'Excellent'
            WHEN 100.0 * defect_qty / (good_qty + defect_qty) <= 7 THEN 'Acceptable'
            ELSE 'Needs attention' END AS quality_grade
FROM production_results
ORDER BY order_id;

-- 3. Статус остатка сырья на складе 1
SELECT m.name, i.quantity, m.reorder_level,
       CASE WHEN i.quantity = 0                THEN 'OUT OF STOCK'
            WHEN i.quantity < m.reorder_level  THEN 'REORDER'
            ELSE 'OK' END AS stock_status
FROM inventory i
JOIN materials m ON m.material_id = i.material_id
WHERE i.warehouse_id = 1
ORDER BY m.name;

-- ---------------------------------------------------------------------
-- ЧАСТЬ 2. UPDATE (с откатом)
-- ---------------------------------------------------------------------

-- 4. Подорожание лака на 10 %: цена в списанных заказах не меняется,
--    потому что хранится в material_usage.unit_cost_at_use
BEGIN;
UPDATE materials SET unit_cost = ROUND(unit_cost * 1.10, 4) WHERE name = 'Varnish';
SELECT name, unit_cost FROM materials WHERE name = 'Varnish';
SELECT order_id, unit_cost_at_use FROM material_usage
WHERE material_id = (SELECT material_id FROM materials WHERE name = 'Varnish')
ORDER BY order_id;
ROLLBACK;

-- 5. Изменить норму расхода в рецептуре через функцию
BEGIN;
SELECT fn_set_bom(1, 2, 18);
SELECT quantity_per_unit FROM bills_of_materials WHERE product_id = 1 AND material_id = 2;
ROLLBACK;

-- ---------------------------------------------------------------------
-- ЧАСТЬ 3. DELETE (с откатом)
-- ---------------------------------------------------------------------

-- 6. Удалить плановый заказ, который так и не запустили
BEGIN;
DELETE FROM production_orders WHERE order_id = 4 AND status = 'planned';
SELECT order_id, status FROM production_orders ORDER BY order_id;
ROLLBACK;

-- 7. Попытка удалить изделие, на которое есть заказы: запрещено внешним ключом
DO $$
BEGIN
    DELETE FROM products WHERE product_id = 1;
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'Expected error: %', SQLERRM;
END $$;

-- ---------------------------------------------------------------------
-- ЧАСТЬ 4. Проверка ограничений и триггеров
-- ---------------------------------------------------------------------

-- 8. Нельзя вернуть завершённый заказ в статус planned (trg_orders_status_flow)
DO $$
BEGIN
    UPDATE production_orders SET status = 'planned' WHERE order_id = 1;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Expected error: %', SQLERRM;
END $$;

-- 9. Нельзя записать брака больше, чем в итоге выпуска (trg_defects_within_result)
DO $$
BEGIN
    PERFORM fn_record_defect(1, 'Extra defect', 1, 'must be rejected');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Expected error: %', SQLERRM;
END $$;

-- 10. Остаток на складе не может стать отрицательным (CHECK)
DO $$
BEGIN
    UPDATE inventory SET quantity = -1 WHERE warehouse_id = 1 AND material_id = 1;
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'Expected error: %', SQLERRM;
END $$;

-- 11. Заказ на изделие без рецептуры открыть нельзя
BEGIN;
INSERT INTO products(sku, name, category_id, sale_price) VALUES ('TST-1', 'Test item', 1, 10);
DO $$
BEGIN
    PERFORM fn_open_production_order((SELECT product_id FROM products WHERE sku = 'TST-1'), 1, 1, 5);
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Expected error: %', SQLERRM;
END $$;
ROLLBACK;
