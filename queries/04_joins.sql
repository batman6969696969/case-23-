-- =====================================================================
-- 04_joins.sql : INNER / LEFT JOIN, несколько таблиц, подзапросы, оконная функция
-- =====================================================================
SET search_path TO mms;

-- 1. Изделия с категорией
SELECT p.name AS product, c.name AS category, p.sale_price
FROM products p
JOIN product_categories c ON c.category_id = p.category_id
ORDER BY c.name;

-- 2. Рецептура: что нужно на одно изделие
SELECT p.name AS product, m.name AS material, b.quantity_per_unit, m.unit
FROM bills_of_materials b
JOIN products  p ON p.product_id  = b.product_id
JOIN materials m ON m.material_id = b.material_id
ORDER BY p.name, m.name;

-- 3. Заказы с изделием, линией и мастером
SELECT o.order_id, p.name AS product, l.name AS line, e.full_name AS supervisor,
       o.planned_qty, o.status
FROM production_orders o
JOIN products         p ON p.product_id  = o.product_id
JOIN production_lines l ON l.line_id     = o.line_id
JOIN employees        e ON e.employee_id = o.supervisor_id
ORDER BY o.order_id;

-- 4. LEFT JOIN: все заказы и их итоги (у незавершённых итога нет)
SELECT o.order_id, o.status, r.good_qty, r.defect_qty
FROM production_orders o
LEFT JOIN production_results r ON r.order_id = o.order_id
ORDER BY o.order_id;

-- 5. Изделия, по которым ещё не было ни одного заказа (LEFT JOIN + IS NULL)
SELECT p.name
FROM products p
LEFT JOIN production_orders o ON o.product_id = p.product_id
WHERE o.order_id IS NULL;

-- 6. Сырьё и его поставщик
SELECT m.name AS material, s.name AS supplier, s.phone
FROM materials m
JOIN suppliers s ON s.supplier_id = m.supplier_id
ORDER BY s.name, m.name;

-- 7. Журнал брака с проверкой, контролёром и изделием
SELECT d.defect_id, p.name AS product, d.defect_type, d.quantity,
       e.full_name AS inspector, q.checked_at::date AS checked
FROM defects d
JOIN quality_checks q    ON q.check_id    = d.check_id
JOIN employees e         ON e.employee_id = q.inspector_id
JOIN production_orders o ON o.order_id    = d.order_id
JOIN products p          ON p.product_id  = o.product_id
ORDER BY d.defect_id;

-- 8. Подзапрос: заказы, где брака больше среднего
SELECT order_id, good_qty, defect_qty
FROM production_results
WHERE defect_qty > (SELECT AVG(defect_qty) FROM production_results);

-- 9. Подзапрос EXISTS: сырьё, которое есть хотя бы в одной закупке в пути
SELECT m.name
FROM materials m
WHERE EXISTS (SELECT 1
              FROM purchase_order_items pi
              JOIN purchase_orders po ON po.po_id = pi.po_id
              WHERE pi.material_id = m.material_id AND po.status = 'ordered');

-- 10. Оконная функция: расход сырья на заказ и доля каждой позиции в стоимости
SELECT mu.order_id, m.name AS material,
       ROUND(mu.quantity_used * mu.unit_cost_at_use, 2) AS amount,
       ROUND(100 * mu.quantity_used * mu.unit_cost_at_use
             / SUM(mu.quantity_used * mu.unit_cost_at_use) OVER (PARTITION BY mu.order_id), 1) AS share_pct
FROM material_usage mu
JOIN materials m ON m.material_id = mu.material_id
ORDER BY mu.order_id, amount DESC;
