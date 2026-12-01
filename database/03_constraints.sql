-- =====================================================================
-- 03_constraints.sql : дополнительные ограничения, бизнес-функции, триггеры
--   Функции:
--   1) fn_set_bom                   – определить/изменить рецептуру (BOM)
--   2) fn_open_production_order     – открыть производственный заказ
--   3) fn_start_production_order    – проверить сырьё и списать его со склада
--   4) fn_complete_production_order – зафиксировать выпуск (годное / брак)
--   5) fn_register_quality_check + fn_record_defect – журнал брака
--   6) fn_receive_purchase_order    – оприходовать закупку
--   Триггеры:
--   trg_orders_status_flow   – допустимые переходы статуса заказа
--   trg_defects_within_result – брак в журнале не больше брака в итоге выпуска
-- =====================================================================
SET search_path TO mms;

-- Дополнительные ограничения
ALTER TABLE production_orders
    ADD CONSTRAINT chk_orders_dates
    CHECK (completed_at IS NULL OR started_at IS NULL OR completed_at >= started_at);
ALTER TABLE production_results
    ADD CONSTRAINT chk_results_total CHECK (good_qty + defect_qty > 0);

-- Индексы под отчёты
CREATE INDEX idx_quality_order   ON quality_checks(order_id);
CREATE INDEX idx_usage_material  ON material_usage(material_id);
CREATE INDEX idx_orders_product  ON production_orders(product_id);

-- ---------------------------------------------------------------------
-- БИЗНЕС-ФУНКЦИИ
-- ---------------------------------------------------------------------

-- 1. Рецептура: добавить компонент или обновить норму расхода
CREATE OR REPLACE FUNCTION fn_set_bom(p_product_id INT, p_material_id INT, p_qty NUMERIC)
RETURNS VOID LANGUAGE plpgsql SET search_path = mms AS $$
BEGIN
    INSERT INTO bills_of_materials(product_id, material_id, quantity_per_unit)
    VALUES (p_product_id, p_material_id, p_qty)
    ON CONFLICT (product_id, material_id)
    DO UPDATE SET quantity_per_unit = EXCLUDED.quantity_per_unit;
END $$;

-- 2. Открыть производственный заказ (только если у изделия есть рецептура)
CREATE OR REPLACE FUNCTION fn_open_production_order(
    p_product_id INT, p_line_id INT, p_supervisor_id INT, p_planned_qty INT)
RETURNS INT LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE v_id INT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM bills_of_materials WHERE product_id = p_product_id) THEN
        RAISE EXCEPTION 'Product % has no BOM: define the recipe first', p_product_id;
    END IF;

    INSERT INTO production_orders(product_id, line_id, supervisor_id, planned_qty)
    VALUES (p_product_id, p_line_id, p_supervisor_id, p_planned_qty)
    RETURNING order_id INTO v_id;

    RETURN v_id;
END $$;

-- 3. Запустить заказ: проверить достаточность сырья и списать его
--    Всё выполняется в одной транзакции вызова: либо списано всё, либо ничего.
CREATE OR REPLACE FUNCTION fn_start_production_order(p_order_id INT, p_warehouse_id INT)
RETURNS VOID LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE
    o         production_orders%ROWTYPE;
    r         RECORD;
    v_missing TEXT := '';
BEGIN
    SELECT * INTO o FROM production_orders WHERE order_id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Production order % not found', p_order_id;
    END IF;
    IF o.status <> 'planned' THEN
        RAISE EXCEPTION 'Order % has status %, only planned orders can be started', p_order_id, o.status;
    END IF;

    -- шаг 1: проверка наличия
    FOR r IN
        SELECT m.name,
               b.quantity_per_unit * o.planned_qty AS need,
               COALESCE(i.quantity, 0)             AS have
        FROM bills_of_materials b
        JOIN materials m ON m.material_id = b.material_id
        LEFT JOIN inventory i ON i.material_id = b.material_id
                             AND i.warehouse_id = p_warehouse_id
        WHERE b.product_id = o.product_id
    LOOP
        IF r.have < r.need THEN
            v_missing := v_missing || format('%s (need %s, have %s); ', r.name, r.need, r.have);
        END IF;
    END LOOP;

    IF v_missing <> '' THEN
        RAISE EXCEPTION 'Not enough raw materials in warehouse %: %', p_warehouse_id, v_missing;
    END IF;

    -- шаг 2: списание
    FOR r IN
        SELECT b.material_id,
               b.quantity_per_unit * o.planned_qty AS need,
               m.unit_cost
        FROM bills_of_materials b
        JOIN materials m ON m.material_id = b.material_id
        WHERE b.product_id = o.product_id
    LOOP
        UPDATE inventory
           SET quantity = quantity - r.need
         WHERE warehouse_id = p_warehouse_id AND material_id = r.material_id;

        INSERT INTO material_usage(order_id, material_id, warehouse_id, quantity_used, unit_cost_at_use)
        VALUES (p_order_id, r.material_id, p_warehouse_id, r.need, r.unit_cost);

        INSERT INTO stock_movements(warehouse_id, material_id, movement_type, quantity,
                                    reference_type, reference_id)
        VALUES (p_warehouse_id, r.material_id, 'production_out', -r.need,
                'production_order', p_order_id);
    END LOOP;

    UPDATE production_orders
       SET status = 'in_progress', started_at = now()
     WHERE order_id = p_order_id;
END $$;

-- 4. Завершить заказ: записать годные и бракованные изделия
CREATE OR REPLACE FUNCTION fn_complete_production_order(p_order_id INT, p_good INT, p_defect INT)
RETURNS VOID LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE o production_orders%ROWTYPE;
BEGIN
    SELECT * INTO o FROM production_orders WHERE order_id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Production order % not found', p_order_id;
    END IF;
    IF o.status <> 'in_progress' THEN
        RAISE EXCEPTION 'Order % has status %, expected in_progress', p_order_id, o.status;
    END IF;
    IF p_good < 0 OR p_defect < 0 OR p_good + p_defect = 0 THEN
        RAISE EXCEPTION 'Invalid quantities: good=%, defect=%', p_good, p_defect;
    END IF;
    IF p_good + p_defect > o.planned_qty THEN
        RAISE EXCEPTION 'Produced (%) exceeds planned quantity (%)', p_good + p_defect, o.planned_qty;
    END IF;

    INSERT INTO production_results(order_id, good_qty, defect_qty)
    VALUES (p_order_id, p_good, p_defect);

    UPDATE production_orders
       SET status = 'completed', completed_at = now()
     WHERE order_id = p_order_id;
END $$;

-- 5a. Проверка качества по заказу
CREATE OR REPLACE FUNCTION fn_register_quality_check(
    p_order_id INT, p_inspector_id INT, p_sample INT, p_passed BOOLEAN, p_notes TEXT DEFAULT NULL)
RETURNS INT LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE v_id INT;
BEGIN
    INSERT INTO quality_checks(order_id, inspector_id, sample_size, passed, notes)
    VALUES (p_order_id, p_inspector_id, p_sample, p_passed, p_notes)
    RETURNING check_id INTO v_id;
    RETURN v_id;
END $$;

-- 5b. Запись брака (Defects), привязанная к проверке качества
CREATE OR REPLACE FUNCTION fn_record_defect(
    p_check_id INT, p_type VARCHAR, p_qty INT, p_description TEXT DEFAULT NULL)
RETURNS INT LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE v_order INT; v_id INT;
BEGIN
    SELECT order_id INTO v_order FROM quality_checks WHERE check_id = p_check_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Quality check % not found', p_check_id;
    END IF;

    INSERT INTO defects(check_id, order_id, defect_type, quantity, description)
    VALUES (p_check_id, v_order, p_type, p_qty, p_description)
    RETURNING defect_id INTO v_id;
    RETURN v_id;
END $$;

-- 6. Оприходовать закупку: увеличить остатки и записать движение
CREATE OR REPLACE FUNCTION fn_receive_purchase_order(p_po_id INT)
RETURNS VOID LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE
    po purchase_orders%ROWTYPE;
    r  RECORD;
BEGIN
    SELECT * INTO po FROM purchase_orders WHERE po_id = p_po_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Purchase order % not found', p_po_id;
    END IF;
    IF po.status <> 'ordered' THEN
        RAISE EXCEPTION 'Purchase order % has status %, expected ordered', p_po_id, po.status;
    END IF;

    FOR r IN SELECT material_id, quantity FROM purchase_order_items WHERE po_id = p_po_id LOOP
        INSERT INTO inventory(warehouse_id, material_id, quantity)
        VALUES (po.warehouse_id, r.material_id, r.quantity)
        ON CONFLICT (warehouse_id, material_id)
        DO UPDATE SET quantity = inventory.quantity + EXCLUDED.quantity;

        INSERT INTO stock_movements(warehouse_id, material_id, movement_type, quantity,
                                    reference_type, reference_id)
        VALUES (po.warehouse_id, r.material_id, 'purchase_in', r.quantity,
                'purchase_order', p_po_id);
    END LOOP;

    UPDATE purchase_orders SET status = 'received', received_date = CURRENT_DATE
     WHERE po_id = p_po_id;
END $$;

-- ---------------------------------------------------------------------
-- ТРИГГЕРЫ
-- ---------------------------------------------------------------------

-- T1. Статус заказа меняется только вперёд:
--     planned -> in_progress -> completed, отмена возможна до завершения
CREATE OR REPLACE FUNCTION trg_order_status_flow() RETURNS trigger
LANGUAGE plpgsql SET search_path = mms AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;
    IF (OLD.status, NEW.status) IN (('planned','in_progress'), ('planned','cancelled'),
                                    ('in_progress','completed'), ('in_progress','cancelled')) THEN
        RETURN NEW;
    END IF;
    RAISE EXCEPTION 'Order %: transition % -> % is not allowed', OLD.order_id, OLD.status, NEW.status;
END $$;

CREATE TRIGGER trg_orders_status_flow
BEFORE UPDATE OF status ON production_orders
FOR EACH ROW EXECUTE FUNCTION trg_order_status_flow();

-- T2. Сумма брака в журнале defects не должна превышать брак,
--     зафиксированный в итоге выпуска (production_results)
CREATE OR REPLACE FUNCTION trg_defect_within_result() RETURNS trigger
LANGUAGE plpgsql SET search_path = mms AS $$
DECLARE v_limit INT; v_sum INT;
BEGIN
    SELECT defect_qty INTO v_limit FROM production_results WHERE order_id = NEW.order_id;
    IF v_limit IS NULL THEN
        RETURN NEW;                       -- выпуск ещё не зафиксирован
    END IF;
    SELECT COALESCE(SUM(quantity), 0) INTO v_sum FROM defects WHERE order_id = NEW.order_id;
    IF v_sum > v_limit THEN
        RAISE EXCEPTION 'Order %: logged defects (%) exceed defects in the result (%)',
                        NEW.order_id, v_sum, v_limit;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_defects_within_result
AFTER INSERT ON defects
FOR EACH ROW EXECUTE FUNCTION trg_defect_within_result();
