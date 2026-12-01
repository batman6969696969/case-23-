-- =====================================================================
-- 02_insert_data.sql : тестовые данные (мебельное производство)
-- =====================================================================
SET search_path TO mms;

INSERT INTO product_categories(name) VALUES ('Chairs'), ('Tables'), ('Storage');

INSERT INTO products(sku, name, category_id, unit, sale_price, labor_cost_per_unit) VALUES
 ('CH-001', 'Oak Chair',    1, 'pcs',  45.00,  6.00),
 ('TB-001', 'Dining Table', 2, 'pcs', 220.00, 25.00),
 ('WD-001', 'Wardrobe',     3, 'pcs', 380.00, 40.00);

INSERT INTO suppliers(name, phone, email) VALUES
 ('TimberCo',     '+7 727 100 00 01', 'sales@timberco.example'),
 ('HardwarePlus', '+7 727 100 00 02', 'orders@hardwareplus.example'),
 ('ChemCoat',     '+7 727 100 00 03', 'info@chemcoat.example');

INSERT INTO materials(name, unit, unit_cost, supplier_id, reorder_level) VALUES
 ('Oak board',     'm2',  12.5000, 1,  100),
 ('Screws',        'pcs',  0.0500, 2, 2000),
 ('Varnish',       'l',    8.0000, 3,   30),
 ('Fabric',        'm',    5.5000, 1,   50),
 ('Metal bracket', 'pcs',  0.8000, 2,  300);

INSERT INTO production_lines(name, capacity_per_shift) VALUES
 ('Line A (chairs)',   120),
 ('Line B (tables)',    50),
 ('Line C (cabinets)',  30);

INSERT INTO employees(full_name, position, line_id) VALUES
 ('Aigerim Seitova',  'Line supervisor', 1),
 ('Daniyar Kenzhebay','Line supervisor', 2),
 ('Marat Bekov',      'QC inspector',    NULL),
 ('Aliya Tursyn',     'Line supervisor', 3),
 ('Sergey Petrov',    'QC inspector',    NULL);

INSERT INTO warehouses(name, location) VALUES
 ('Main warehouse',    'Almaty, Plant 1'),
 ('Reserve warehouse', 'Almaty, Plant 2');

-- Рецептуры (BOM): расход сырья на одно изделие
INSERT INTO bills_of_materials(product_id, material_id, quantity_per_unit) VALUES
 (1, 1, 0.8),
 (1, 2, 16),
 (1, 3, 0.2),
 (1, 4, 0.5),
 (2, 1, 2.5),
 (2, 2, 24),
 (2, 3, 0.5),
 (2, 5, 4),
 (3, 1, 6),
 (3, 2, 60),
 (3, 3, 1.2),
 (3, 5, 10);

-- Начальные остатки
INSERT INTO inventory(warehouse_id, material_id, quantity) VALUES
 (1, 1,  400), (1, 2, 6000), (1, 3, 80), (1, 4, 120), (1, 5, 800),
 (2, 1,  100), (2, 2, 1000), (2, 3, 10),              (2, 5, 200);

-- Закупки в пути (ещё не получены)
INSERT INTO purchase_orders(supplier_id, warehouse_id) VALUES (1, 1), (3, 1);
INSERT INTO purchase_order_items(po_id, material_id, quantity, unit_price) VALUES
 (1, 1, 500, 12.5000),   -- дуб от TimberCo
 (2, 3, 100,  8.0000);   -- лак от ChemCoat
