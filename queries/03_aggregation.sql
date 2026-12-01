-- =====================================================================
-- 03_aggregation.sql : COUNT, SUM, AVG, MIN, MAX, GROUP BY, HAVING
-- =====================================================================
SET search_path TO mms;

-- 1. Количество изделий в каждой категории
SELECT c.name AS category, COUNT(p.product_id) AS products
FROM product_categories c
LEFT JOIN products p ON p.category_id = c.category_id
GROUP BY c.name
ORDER BY c.name;

-- 2. Общие показатели выпуска
SELECT SUM(good_qty)               AS good_total,
       SUM(defect_qty)             AS defect_total,
       SUM(good_qty + defect_qty)  AS produced_total
FROM production_results;

-- 3. Средняя, минимальная и максимальная цена продажи
SELECT ROUND(AVG(sale_price), 2) AS avg_price,
       MIN(sale_price)           AS min_price,
       MAX(sale_price)           AS max_price
FROM products;

-- 4. Заказы по статусам
SELECT status, COUNT(*) AS orders, SUM(planned_qty) AS planned_units
FROM production_orders
GROUP BY status
ORDER BY status;

-- 5. Стоимость списанного сырья по каждому заказу
SELECT order_id, ROUND(SUM(quantity_used * unit_cost_at_use), 2) AS material_cost
FROM material_usage
GROUP BY order_id
ORDER BY order_id;

-- 6. Расход каждого сырья по всем заказам
SELECT m.name AS material, SUM(u.quantity_used) AS used_total
FROM material_usage u
JOIN materials m ON m.material_id = u.material_id
GROUP BY m.name
ORDER BY used_total DESC;

-- 7. Брак по типам, только типы с суммой от 3 штук (HAVING)
SELECT defect_type, SUM(quantity) AS pieces
FROM defects
GROUP BY defect_type
HAVING SUM(quantity) >= 3
ORDER BY pieces DESC;

-- 8. Суммарный остаток каждого сырья по всем складам
SELECT m.name AS material, SUM(i.quantity) AS stock_total
FROM inventory i
JOIN materials m ON m.material_id = i.material_id
GROUP BY m.name
ORDER BY m.name;

-- 9. Сколько проверок качества провёл каждый контролёр
SELECT e.full_name AS inspector, COUNT(q.check_id) AS checks, SUM(q.sample_size) AS inspected_units
FROM employees e
JOIN quality_checks q ON q.inspector_id = e.employee_id
GROUP BY e.full_name
ORDER BY checks DESC, e.full_name;

-- 10. Объём закупок в пути по поставщикам
SELECT s.name AS supplier, SUM(pi.quantity * pi.unit_price) AS ordered_amount
FROM purchase_orders po
JOIN suppliers s ON s.supplier_id = po.supplier_id
JOIN purchase_order_items pi ON pi.po_id = po.po_id
WHERE po.status = 'ordered'
GROUP BY s.name
ORDER BY ordered_amount DESC;
