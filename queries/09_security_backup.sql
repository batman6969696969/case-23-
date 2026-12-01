-- =====================================================================
-- 09_security_backup.sql : безопасность и резервное копирование (тема 15 недели)
-- Роль только для чтения, GRANT / REVOKE, проверка прав.
-- Запускать от имени postgres. Роль создаётся на весь сервер, а не в схеме.
-- =====================================================================

-- 1. Удаляем роль, если она осталась после прошлого запуска
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'mms_analyst') THEN
        DROP OWNED BY mms_analyst;
        DROP ROLE mms_analyst;
    END IF;
END $$;

-- 2. Роль аналитика: только чтение схемы mms
CREATE ROLE mms_analyst LOGIN PASSWORD 'analyst123';
GRANT USAGE ON SCHEMA mms TO mms_analyst;
GRANT SELECT ON ALL TABLES IN SCHEMA mms TO mms_analyst;

-- 3. Данные сотрудников аналитику не нужны
REVOKE SELECT ON mms.employees FROM mms_analyst;

-- 4. Какие права выданы
SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'mms_analyst'
ORDER BY table_name;

-- 5. Проверка от имени аналитика
SET ROLE mms_analyst;
SELECT count(*) AS products_count FROM mms.products;       -- читать можно

DO $$
BEGIN
    UPDATE mms.products SET sale_price = 1;                 -- менять нельзя
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Изменение запрещено: %', SQLERRM;
END $$;

DO $$
BEGIN
    PERFORM * FROM mms.employees;                           -- сотрудники закрыты
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Чтение запрещено: %', SQLERRM;
END $$;
RESET ROLE;

-- 6. Резервная копия и восстановление (выполняются в терминале, не в SQL):
--    pg_dump -U postgres -d postgres -n mms -F c -f mms.backup
--    pg_restore -U postgres -d postgres -c mms.backup
--    В pgAdmin: ПКМ на базе > Backup... (формат Custom, имя файла mms.backup),
--    восстановление: ПКМ на базе > Restore...
