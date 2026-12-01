-- =====================================================================
-- 06_business_analysis.sql : бизнес-аналитика (представления и отчёты)
--   A) себестоимость единицы продукции
--   B) процент брака и потери
--   C) достаточность запасов сырья
-- =====================================================================
SET search_path TO mms;

-- ---------- A. Себестоимость ----------
-- По каждому завершённому заказу: материалы + труд, делённые на годные изделия
-- (брак «ложится» на годные, поэтому себестоимость честно растёт вместе с браком)
CREATE OR REPLACE VIEW v_order_cost AS
SELECT po.order_id,
       p.product_id,
       p.name                                             AS product,
       pr.good_qty,
       pr.defect_qty,
       mc.material_cost,
       p.labor_cost_per_unit * (pr.good_qty + pr.defect_qty) AS labor_cost,
       mc.material_cost + p.labor_cost_per_unit * (pr.good_qty + pr.defect_qty) AS total_cost,
       ROUND((mc.material_cost + p.labor_cost_per_unit * (pr.good_qty + pr.defect_qty))
             / NULLIF(pr.good_qty, 0), 2)                 AS cost_per_good_unit
FROM production_orders po
JOIN products           p  ON p.product_id = po.product_id
JOIN production_results pr ON pr.order_id  = po.order_id
JOIN (SELECT order_id, SUM(quantity_used * unit_cost_at_use) AS material_cost
      FROM material_usage GROUP BY order_id) mc ON mc.order_id = po.order_id
WHERE po.status = 'completed';

-- Сводно по изделию + маржа к цене продажи
CREATE OR REPLACE VIEW v_product_unit_cost AS
SELECT c.product_id,
       c.product,
       SUM(c.good_qty)                                         AS good_total,
       SUM(c.total_cost)                                       AS total_cost,
       ROUND(SUM(c.total_cost) / NULLIF(SUM(c.good_qty), 0), 2) AS unit_cost,
       p.sale_price,
       ROUND(p.sale_price - SUM(c.total_cost) / NULLIF(SUM(c.good_qty), 0), 2) AS margin_per_unit
FROM v_order_cost c
JOIN products p ON p.product_id = c.product_id
GROUP BY c.product_id, c.product, p.sale_price;

-- ---------- B. Брак ----------
CREATE OR REPLACE VIEW v_defect_rate AS
SELECT p.product_id,
       p.name                                    AS product,
       SUM(pr.good_qty + pr.defect_qty)          AS produced_total,
       SUM(pr.defect_qty)                        AS defect_total,
       ROUND(100.0 * SUM(pr.defect_qty)
             / NULLIF(SUM(pr.good_qty + pr.defect_qty), 0), 2) AS defect_pct
FROM production_results pr
JOIN production_orders po ON po.order_id = pr.order_id
JOIN products p           ON p.product_id = po.product_id
GROUP BY p.product_id, p.name;

-- Структура брака по типам (Парето)
CREATE OR REPLACE VIEW v_defect_by_type AS
SELECT d.defect_type,
       SUM(d.quantity) AS qty,
       ROUND(100.0 * SUM(d.quantity) / SUM(SUM(d.quantity)) OVER (), 1) AS share_pct
FROM defects d
GROUP BY d.defect_type;

-- Потери от брака в деньгах (стоимость сырья + труд, ушедшие в брак)
CREATE OR REPLACE VIEW v_defect_loss AS
SELECT c.order_id,
       c.product,
       c.defect_qty,
       ROUND(c.total_cost * c.defect_qty / NULLIF(c.good_qty + c.defect_qty, 0), 2) AS loss_amount
FROM v_order_cost c;

-- ---------- C. Достаточность сырья ----------
-- Потребность = рецептура x план по заказам в статусе planned (ещё не списано)
CREATE OR REPLACE VIEW v_material_sufficiency AS
SELECT m.material_id,
       m.name                                         AS material,
       m.unit,
       COALESCE(s.stock, 0)                           AS stock_total,
       m.reorder_level,
       COALESCE(n.need, 0)                            AS required_for_planned,
       COALESCE(s.stock, 0) - COALESCE(n.need, 0)     AS balance,
       COALESCE(q.incoming, 0)                        AS incoming_po,
       COALESCE(s.stock, 0) - COALESCE(n.need, 0) + COALESCE(q.incoming, 0) AS balance_with_po,
       CASE
         WHEN COALESCE(s.stock, 0) - COALESCE(n.need, 0) < 0 THEN 'DEFICIT'
         WHEN COALESCE(s.stock, 0) < m.reorder_level          THEN 'LOW'
         ELSE 'OK'
       END                                            AS status
FROM materials m
LEFT JOIN (SELECT material_id, SUM(quantity) AS stock
           FROM inventory GROUP BY material_id) s ON s.material_id = m.material_id
LEFT JOIN (SELECT b.material_id, SUM(b.quantity_per_unit * po.planned_qty) AS need
           FROM production_orders po
           JOIN bills_of_materials b ON b.product_id = po.product_id
           WHERE po.status = 'planned'
           GROUP BY b.material_id) n ON n.material_id = m.material_id
LEFT JOIN (SELECT i.material_id, SUM(i.quantity) AS incoming
           FROM purchase_order_items i
           JOIN purchase_orders o ON o.po_id = i.po_id
           WHERE o.status = 'ordered'
           GROUP BY i.material_id) q ON q.material_id = m.material_id;

-- =====================================================================
-- Запросы для отчёта
-- =====================================================================
\echo '--- A1. Себестоимость по заказам ---'
SELECT * FROM v_order_cost ORDER BY order_id;

\echo '--- A2. Себестоимость единицы и маржа по изделиям ---'
SELECT * FROM v_product_unit_cost ORDER BY product_id;

\echo '--- B1. Процент брака по изделиям ---'
SELECT * FROM v_defect_rate ORDER BY defect_pct DESC;

\echo '--- B2. Структура брака по типам ---'
SELECT * FROM v_defect_by_type ORDER BY qty DESC;

\echo '--- B3. Потери от брака в деньгах ---'
SELECT * FROM v_defect_loss ORDER BY loss_amount DESC;

\echo '--- B4. Общий процент брака по заводу ---'
SELECT SUM(defect_qty) AS defects, SUM(good_qty + defect_qty) AS produced,
       ROUND(100.0 * SUM(defect_qty) / SUM(good_qty + defect_qty), 2) AS defect_pct
FROM production_results;

\echo '--- C1. Достаточность сырья под плановые заказы ---'
SELECT * FROM v_material_sufficiency ORDER BY balance;

\echo '--- C2. Оприходуем закупку лака (PO 2) и смотрим снова (с откатом) ---'
BEGIN;
SELECT fn_receive_purchase_order(2);
SELECT material, stock_total, required_for_planned, balance, status
FROM v_material_sufficiency WHERE material = 'Varnish';
ROLLBACK;

\echo '--- C3. Остатки по складам после всех операций ---'
SELECT i.warehouse_id, i.material_id, i.quantity AS inventory_qty
FROM inventory i
ORDER BY 1, 2;
