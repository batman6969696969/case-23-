-- =====================================================================
-- 04_business_demo.sql : сценарий работы бизнес-функций
-- =====================================================================
SET search_path TO mms;

-- Три заказа проходят полный цикл: открыть -> списать сырьё -> выпуск
SELECT fn_open_production_order(1, 1, 1, 100);   -- заказ 1: 100 стульев
SELECT fn_start_production_order(1, 1);
SELECT fn_complete_production_order(1, 94, 6);

SELECT fn_open_production_order(2, 2, 2, 40);    -- заказ 2: 40 столов
SELECT fn_start_production_order(2, 1);
SELECT fn_complete_production_order(2, 38, 2);

SELECT fn_open_production_order(3, 3, 4, 30);    -- заказ 3: 30 шкафов
SELECT fn_start_production_order(3, 1);
SELECT fn_complete_production_order(3, 27, 3);

-- Заказ 4 только открыт (planned) – он нужен для анализа достаточности сырья
SELECT fn_open_production_order(1, 1, 1, 200);

-- Попытка запуска заказа 4 должна упасть: сырья на складе не хватает
DO $$
BEGIN
    PERFORM fn_start_production_order(4, 1);
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ожидаемая ошибка: %', SQLERRM;
END $$;

-- Проверки качества и журнал брака (сумма брака = defect_qty заказа)
SELECT fn_register_quality_check(1, 3, 100, FALSE, 'Final inspection, batch 1');
SELECT fn_record_defect(1, 'Scratch',         4, 'Surface scratches after varnishing');
SELECT fn_record_defect(1, 'Loose joint',     2, 'Leg joint not tight');

SELECT fn_register_quality_check(2, 5,  40, FALSE, 'Final inspection, batch 2');
SELECT fn_record_defect(2, 'Wrong dimension', 2, 'Tabletop 5 mm out of tolerance');

SELECT fn_register_quality_check(3, 3,  30, FALSE, 'Final inspection, batch 3');
SELECT fn_record_defect(3, 'Paint flaw',      3, 'Uneven coating on door panels');
