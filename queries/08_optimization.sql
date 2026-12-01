-- =====================================================================
-- 08_optimization.sql : анализ и оптимизация запросов (тема 14 недели)
-- EXPLAIN, EXPLAIN ANALYZE, индексы, JOIN и подзапросы.
-- После запуска файла индекс удаляется, база остаётся прежней.
-- =====================================================================
SET search_path TO mms;

-- 1. EXPLAIN: план запроса без выполнения
EXPLAIN
SELECT * FROM production_orders WHERE status = 'planned';

-- 2. EXPLAIN ANALYZE: план и фактическое время выполнения JOIN-запроса
EXPLAIN ANALYZE
SELECT o.order_id, p.name, SUM(mu.quantity_used * mu.unit_cost_at_use) AS material_cost
FROM production_orders o
JOIN products p        ON p.product_id = o.product_id
JOIN material_usage mu ON mu.order_id  = o.order_id
GROUP BY o.order_id, p.name;

-- 3. Поиск по столбцу без индекса: Seq Scan
EXPLAIN ANALYZE
SELECT * FROM defects WHERE defect_type = 'Scratch';

-- 4. Создаём индекс и повторяем запрос.
--    Таблица маленькая, поэтому планировщик сам выберет Seq Scan;
--    для демонстрации временно запрещаем его (только в этой сессии).
CREATE INDEX idx_defects_type ON defects(defect_type);
ANALYZE defects;
SET enable_seqscan = off;
EXPLAIN ANALYZE
SELECT * FROM defects WHERE defect_type = 'Scratch';
RESET enable_seqscan;

-- 5. Один и тот же результат двумя способами: подзапрос IN и JOIN
EXPLAIN ANALYZE
SELECT name FROM products
WHERE product_id IN (SELECT product_id FROM production_orders WHERE status = 'completed');

EXPLAIN ANALYZE
SELECT DISTINCT p.name
FROM products p
JOIN production_orders o ON o.product_id = p.product_id
WHERE o.status = 'completed';

-- 6. Убираем учебный индекс
DROP INDEX idx_defects_type;
