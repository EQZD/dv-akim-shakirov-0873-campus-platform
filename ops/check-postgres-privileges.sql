-- Run as a PostgreSQL superuser against campus after provisioning/migration.
-- This is read-only; every row should report the expected value below.
\set ON_ERROR_STOP on

WITH checks(name, actual, expected) AS (
    SELECT 'app_rw can SELECT papers', has_table_privilege('app_rw', 'public.papers', 'SELECT'), true
    UNION ALL
    SELECT 'app_rw can INSERT papers', has_table_privilege('app_rw', 'public.papers', 'INSERT'), true
    UNION ALL
    SELECT 'app_rw can UPDATE papers', has_table_privilege('app_rw', 'public.papers', 'UPDATE'), true
    UNION ALL
    SELECT 'app_rw can DELETE papers', has_table_privilege('app_rw', 'public.papers', 'DELETE'), true
    UNION ALL
    SELECT 'app_rw can CREATE in public', has_schema_privilege('app_rw', 'public', 'CREATE'), false
    UNION ALL
    SELECT 'app_ro can SELECT papers', has_table_privilege('app_ro', 'public.papers', 'SELECT'), true
    UNION ALL
    SELECT 'app_ro can INSERT papers', has_table_privilege('app_ro', 'public.papers', 'INSERT'), false
    UNION ALL
    SELECT 'admin owns every public table', NOT EXISTS (
        SELECT 1
        FROM pg_class AS c
        JOIN pg_namespace AS n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
          AND c.relkind IN ('r', 'p')
          AND pg_get_userbyid(c.relowner) <> 'admin'
    ), true
    UNION ALL
    SELECT 'app_rw owns no public tables', NOT EXISTS (
        SELECT 1
        FROM pg_class AS c
        JOIN pg_namespace AS n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
          AND c.relkind IN ('r', 'p')
          AND (pg_get_userbyid(c.relowner) = 'app_rw'
               OR pg_has_role('app_rw', c.relowner, 'USAGE'))
    ), true
    UNION ALL
    SELECT 'admin owns papers', pg_get_userbyid(c.relowner) = 'admin', true
    FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relname = 'papers'
    UNION ALL
    SELECT 'admin owns papers_id_seq', pg_get_userbyid(c.relowner) = 'admin', true
    FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relname = 'papers_id_seq'
    UNION ALL
    SELECT 'app_rw owns papers or inherits owner role', EXISTS (
        SELECT 1
        FROM pg_class AS c
        JOIN pg_namespace AS n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
          AND c.relname = 'papers'
          AND c.relkind IN ('r', 'p')
          AND (pg_get_userbyid(c.relowner) = 'app_rw'
               OR pg_has_role('app_rw', c.relowner, 'USAGE'))
    ), false
)
SELECT name, actual, expected, actual = expected AS passed
FROM checks;

DO $$
BEGIN
    IF NOT has_table_privilege('app_rw', 'public.papers', 'SELECT')
       OR NOT has_table_privilege('app_rw', 'public.papers', 'INSERT')
       OR NOT has_table_privilege('app_rw', 'public.papers', 'UPDATE')
       OR NOT has_table_privilege('app_rw', 'public.papers', 'DELETE')
       OR has_schema_privilege('app_rw', 'public', 'CREATE')
       OR NOT has_table_privilege('app_ro', 'public.papers', 'SELECT')
       OR has_table_privilege('app_ro', 'public.papers', 'INSERT')
       OR NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relname='papers' AND pg_get_userbyid(c.relowner)='admin')
       OR NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relname='papers_id_seq' AND pg_get_userbyid(c.relowner)='admin')
       OR EXISTS (
            SELECT 1
            FROM pg_class AS c
            JOIN pg_namespace AS n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
              AND c.relkind IN ('r', 'p')
              AND pg_get_userbyid(c.relowner) <> 'admin'
       )
       OR EXISTS (
            SELECT 1
            FROM pg_class AS c
            JOIN pg_namespace AS n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
              AND c.relkind IN ('r', 'p')
              AND (pg_get_userbyid(c.relowner) = 'app_rw'
                   OR pg_has_role('app_rw', c.relowner, 'USAGE'))
       ) THEN
        RAISE EXCEPTION 'PostgreSQL privilege audit failed';
    END IF;
END;
$$;
