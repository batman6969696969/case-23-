-- =====================================================================
-- 07_transactions.sql : транзакции (тема 13 недели)
-- BEGIN, COMMIT, ROLLBACK, SAVEPOINT, обработка ошибок, блокировки.
-- После запуска файла данные остаются прежними.
-- =====================================================================
SET search_path TO mms;

-- 1. ROLLBACK: изменение внутри транзакции можно отменить
BEGIN;
UPDATE inventory SET quantity = quantity + 100
WHERE warehouse_id = 1 AND material_id = 3;
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 3;   -- внутри транзакции: 104
ROLLBACK;
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 3;   -- после отката: 4

-- 2. COMMIT: изменение сохраняется (потом возвращаем название обратно)
BEGIN;
UPDATE warehouses SET name = name || ' (checked)' WHERE warehouse_id = 2;
COMMIT;
SELECT warehouse_id, name FROM warehouses WHERE warehouse_id = 2;
UPDATE warehouses SET name = replace(name, ' (checked)', '') WHERE warehouse_id = 2;

-- 3. SAVEPOINT: откат только части транзакции
BEGIN;
UPDATE inventory SET quantity = quantity + 10
WHERE warehouse_id = 1 AND material_id = 3;                                  -- шаг 1
SAVEPOINT after_step1;
UPDATE inventory SET quantity = quantity + 500
WHERE warehouse_id = 1 AND material_id = 3;                                  -- шаг 2 (ошибочный)
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 3;   -- 514
ROLLBACK TO SAVEPOINT after_step1;
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 3;   -- 14 (шаг 1 сохранён)
ROLLBACK;                                                                    -- отменяем всё
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 3;   -- 4

-- 4. Обработка ошибки: списание больше остатка отклоняется ограничением CHECK
DO $$
BEGIN
    UPDATE inventory SET quantity = quantity - 100000
    WHERE warehouse_id = 1 AND material_id = 1;
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'Операция отклонена, изменения отменены: %', SQLERRM;
END $$;
SELECT quantity FROM inventory WHERE warehouse_id = 1 AND material_id = 1;   -- остаток прежний: 40

-- 5. Блокировка строки: FOR UPDATE и просмотр блокировок текущей сессии
BEGIN;
SELECT * FROM inventory WHERE warehouse_id = 1 AND material_id = 1 FOR UPDATE;
SELECT l.locktype, l.mode, l.granted
FROM pg_locks l
WHERE l.pid = pg_backend_pid()
  AND l.relation = 'mms.inventory'::regclass;
ROLLBACK;
