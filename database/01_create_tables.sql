-- =====================================================================
-- CASE 23: Manufacturing Management System (PostgreSQL)
-- 01_create_tables.sql : создание таблиц (17 обязательных сущностей)
-- =====================================================================
DROP SCHEMA IF EXISTS mms CASCADE;
CREATE SCHEMA mms;
SET search_path TO mms;

-- ---------- Справочники ----------
CREATE TABLE product_categories (
    category_id   SERIAL PRIMARY KEY,
    name          VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE products (
    product_id          SERIAL PRIMARY KEY,
    sku                 VARCHAR(30)   NOT NULL UNIQUE,
    name                VARCHAR(150)  NOT NULL,
    category_id         INT           NOT NULL REFERENCES product_categories(category_id),
    unit                VARCHAR(10)   NOT NULL DEFAULT 'pcs',
    sale_price          NUMERIC(12,2) NOT NULL CHECK (sale_price >= 0),
    labor_cost_per_unit NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (labor_cost_per_unit >= 0)
);

CREATE TABLE suppliers (
    supplier_id SERIAL PRIMARY KEY,
    name        VARCHAR(150) NOT NULL UNIQUE,
    phone       VARCHAR(30),
    email       VARCHAR(100)
);

CREATE TABLE materials (
    material_id   SERIAL PRIMARY KEY,
    name          VARCHAR(150)  NOT NULL UNIQUE,
    unit          VARCHAR(10)   NOT NULL,
    unit_cost     NUMERIC(12,4) NOT NULL CHECK (unit_cost >= 0),
    supplier_id   INT           NOT NULL REFERENCES suppliers(supplier_id),
    reorder_level NUMERIC(14,3) NOT NULL DEFAULT 0 CHECK (reorder_level >= 0)
);

CREATE TABLE production_lines (
    line_id            SERIAL PRIMARY KEY,
    name               VARCHAR(100) NOT NULL UNIQUE,
    capacity_per_shift INT NOT NULL CHECK (capacity_per_shift > 0)
);

CREATE TABLE employees (
    employee_id SERIAL PRIMARY KEY,
    full_name   VARCHAR(150) NOT NULL,
    position    VARCHAR(80)  NOT NULL,
    line_id     INT REFERENCES production_lines(line_id)   -- NULL, если сотрудник не привязан к линии
);

CREATE TABLE warehouses (
    warehouse_id SERIAL PRIMARY KEY,
    name         VARCHAR(100) NOT NULL UNIQUE,
    location     VARCHAR(150)
);

-- ---------- Рецептура (BOM) ----------
CREATE TABLE bills_of_materials (
    bom_id            SERIAL PRIMARY KEY,
    product_id        INT           NOT NULL REFERENCES products(product_id),
    material_id       INT           NOT NULL REFERENCES materials(material_id),
    quantity_per_unit NUMERIC(12,4) NOT NULL CHECK (quantity_per_unit > 0),
    UNIQUE (product_id, material_id)
);

-- ---------- Производство ----------
CREATE TABLE production_orders (
    order_id     SERIAL PRIMARY KEY,
    product_id   INT         NOT NULL REFERENCES products(product_id),
    line_id      INT         NOT NULL REFERENCES production_lines(line_id),
    supervisor_id INT        NOT NULL REFERENCES employees(employee_id),
    planned_qty  INT         NOT NULL CHECK (planned_qty > 0),
    status       VARCHAR(20) NOT NULL DEFAULT 'planned'
                 CHECK (status IN ('planned','in_progress','completed','cancelled')),
    created_at   TIMESTAMP   NOT NULL DEFAULT now(),
    started_at   TIMESTAMP,
    completed_at TIMESTAMP
);

CREATE TABLE material_usage (            -- факт списания сырья под заказ
    usage_id         SERIAL PRIMARY KEY,
    order_id         INT           NOT NULL REFERENCES production_orders(order_id),
    material_id      INT           NOT NULL REFERENCES materials(material_id),
    warehouse_id     INT           NOT NULL REFERENCES warehouses(warehouse_id),
    quantity_used    NUMERIC(14,3) NOT NULL CHECK (quantity_used > 0),
    unit_cost_at_use NUMERIC(12,4) NOT NULL,   -- цена на момент списания (для себестоимости)
    used_at          TIMESTAMP     NOT NULL DEFAULT now()
);

CREATE TABLE production_results (        -- итог выпуска по заказу
    result_id   SERIAL PRIMARY KEY,
    order_id    INT NOT NULL UNIQUE REFERENCES production_orders(order_id),
    good_qty    INT NOT NULL CHECK (good_qty >= 0),
    defect_qty  INT NOT NULL CHECK (defect_qty >= 0),
    recorded_at TIMESTAMP NOT NULL DEFAULT now()
);

-- ---------- Качество ----------
CREATE TABLE quality_checks (
    check_id     SERIAL PRIMARY KEY,
    order_id     INT       NOT NULL REFERENCES production_orders(order_id),
    inspector_id INT       NOT NULL REFERENCES employees(employee_id),
    checked_at   TIMESTAMP NOT NULL DEFAULT now(),
    sample_size  INT       NOT NULL CHECK (sample_size > 0),
    passed       BOOLEAN   NOT NULL,
    notes        TEXT
);

CREATE TABLE defects (                   -- журнал брака (Defects)
    defect_id   SERIAL PRIMARY KEY,
    check_id    INT         NOT NULL REFERENCES quality_checks(check_id),
    order_id    INT         NOT NULL REFERENCES production_orders(order_id),
    defect_type VARCHAR(80) NOT NULL,
    quantity    INT         NOT NULL CHECK (quantity > 0),
    description TEXT
);

-- ---------- Склад ----------
CREATE TABLE inventory (                 -- текущие остатки сырья по складам
    warehouse_id INT           NOT NULL REFERENCES warehouses(warehouse_id),
    material_id  INT           NOT NULL REFERENCES materials(material_id),
    quantity     NUMERIC(14,3) NOT NULL DEFAULT 0 CHECK (quantity >= 0),  -- запрет отрицательного остатка
    PRIMARY KEY (warehouse_id, material_id)
);

CREATE TABLE stock_movements (           -- журнал движений (+ приход / - расход)
    movement_id    SERIAL PRIMARY KEY,
    warehouse_id   INT           NOT NULL REFERENCES warehouses(warehouse_id),
    material_id    INT           NOT NULL REFERENCES materials(material_id),
    movement_type  VARCHAR(20)   NOT NULL
                   CHECK (movement_type IN ('purchase_in','production_out','adjustment')),
    quantity       NUMERIC(14,3) NOT NULL CHECK (quantity <> 0),
    reference_type VARCHAR(30),
    reference_id   INT,
    created_at     TIMESTAMP     NOT NULL DEFAULT now()
);

-- ---------- Закупки ----------
CREATE TABLE purchase_orders (
    po_id         SERIAL PRIMARY KEY,
    supplier_id   INT         NOT NULL REFERENCES suppliers(supplier_id),
    warehouse_id  INT         NOT NULL REFERENCES warehouses(warehouse_id),
    status        VARCHAR(20) NOT NULL DEFAULT 'ordered'
                  CHECK (status IN ('ordered','received','cancelled')),
    order_date    DATE        NOT NULL DEFAULT CURRENT_DATE,
    received_date DATE
);

CREATE TABLE purchase_order_items (
    item_id     SERIAL PRIMARY KEY,
    po_id       INT           NOT NULL REFERENCES purchase_orders(po_id) ON DELETE CASCADE,
    material_id INT           NOT NULL REFERENCES materials(material_id),
    quantity    NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
    unit_price  NUMERIC(12,4) NOT NULL CHECK (unit_price >= 0)
);

-- ---------- Индексы под частые запросы ----------
CREATE INDEX idx_bom_product        ON bills_of_materials(product_id);
CREATE INDEX idx_orders_status      ON production_orders(status);
CREATE INDEX idx_usage_order        ON material_usage(order_id);
CREATE INDEX idx_defects_order      ON defects(order_id);
CREATE INDEX idx_movements_material ON stock_movements(material_id);
CREATE INDEX idx_poi_po             ON purchase_order_items(po_id);
