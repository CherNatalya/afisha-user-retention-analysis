-- Предварительное исследование исходных данных Яндекс Афиши (PostgreSQL).
-- Запросы предназначены для изучения исходных таблиц до фильтрации в data_extraction.sql.

-- 1. Ключи и связи между таблицами
-- Тип ограничения может быть NULL при ограниченных правах доступа.
SELECT k.table_name, k.column_name, k.constraint_name, c.constraint_type
FROM information_schema.key_column_usage k
LEFT JOIN information_schema.table_constraints c
  ON k.constraint_catalog = c.constraint_catalog
 AND k.constraint_schema = c.constraint_schema
 AND k.constraint_name = c.constraint_name
 AND k.table_schema = c.table_schema
 AND k.table_name = c.table_name
WHERE k.table_schema = 'afisha'
ORDER BY k.table_name, k.constraint_name, k.ordinal_position;


-- 2. Примеры строк и общее количество записей в таблицах
SELECT c.*, count(*) OVER () AS total_rows
FROM afisha.city c
LIMIT 10;
SELECT e.*, count(*) OVER () AS total_rows
FROM afisha.events e
LIMIT 10;
SELECT p.*, count(*) OVER () AS total_rows
FROM afisha.purchases p
LIMIT 10;
SELECT r.*, count(*) OVER () AS total_rows
FROM afisha.regions r
LIMIT 10;
SELECT v.*, count(*) OVER () AS total_rows
FROM afisha.venues v
LIMIT 10;


-- 3. Проверка уникальности идентификаторов
SELECT count(DISTINCT c.city_id) AS dist, count(*)
FROM afisha.city c;
SELECT count(DISTINCT e.event_id) AS dist, count(DISTINCT e.event_name_code) AS dist2, count(*)
FROM afisha.events e;
SELECT count(DISTINCT p.order_id) AS dist, count(*)
FROM afisha.purchases p;
SELECT count(DISTINCT r.region_id) AS dist, count(*)
FROM afisha.regions r;
SELECT count(DISTINCT v.venue_id) AS dist, count(*)
FROM afisha.venues v;

-- 4. Проверка пропущенных значений
-- purchases
SELECT
  count(*) FILTER (WHERE order_id IS NULL) AS order_id,
  count(*) FILTER (WHERE user_id IS NULL) AS user_id,
  count(*) FILTER (WHERE created_dt_msk IS NULL) AS created_dt_msk,
  count(*) FILTER (WHERE created_ts_msk IS NULL) AS created_ts_msk,
  count(*) FILTER (WHERE event_id IS NULL) AS event_id,
  count(*) FILTER (WHERE cinema_circuit IS NULL) AS cinema_circuit,
  count(*) FILTER (WHERE age_limit IS NULL) AS age_limit,
  count(*) FILTER (WHERE currency_code IS NULL) AS currency_code,
  count(*) FILTER (WHERE device_type_canonical IS NULL) AS device_type,
  count(*) FILTER (WHERE revenue IS NULL) AS revenue,
  count(*) FILTER (WHERE service_name IS NULL) AS service_name,
  count(*) FILTER (WHERE tickets_count IS NULL) AS tickets_count,
  count(*) FILTER (WHERE total IS NULL) AS total
FROM afisha.purchases;
-- events
SELECT
  count(*) FILTER (WHERE event_id IS NULL) AS event_id,
  count(*) FILTER (WHERE event_name_code IS NULL) AS event_name_code,
  count(*) FILTER (WHERE event_type_description IS NULL) AS event_type_description,
  count(*) FILTER (WHERE event_type_main IS NULL) AS event_type_main,
  count(*) FILTER (WHERE organizers IS NULL) AS organizers,
  count(*) FILTER (WHERE city_id IS NULL) AS city_id,
  count(*) FILTER (WHERE venue_id IS NULL) AS venue_id
FROM afisha.events;
-- venues, city, regions
SELECT * FROM afisha.venues WHERE venue_id IS NULL OR venue_name IS NULL OR address IS NULL;
SELECT * FROM afisha.city   WHERE city_id IS NULL OR city_name IS NULL OR region_id IS NULL;
SELECT * FROM afisha.regions WHERE region_id IS NULL OR region_name IS NULL;


-- 5. Проверка категориальных признаков
-- Типы устройств
SELECT device_type_canonical, count(*)
FROM afisha.purchases
GROUP BY device_type_canonical
ORDER BY count(*) DESC;
-- Валюты
SELECT currency_code, count(*)
FROM afisha.purchases
GROUP BY currency_code
ORDER BY count(*) DESC;
-- Регионы и города
SELECT region_name, count(*) FROM afisha.regions GROUP BY region_name ORDER BY region_name;
SELECT city_name, count(*) FROM afisha.city   GROUP BY city_name   ORDER BY city_name;
-- Типы мероприятий
SELECT event_type_main, count(*)
FROM afisha.events
GROUP BY event_type_main
ORDER BY count(*) DESC;
-- Возрастные ограничения
SELECT age_limit, count(*) FROM afisha.purchases GROUP BY age_limit ORDER BY age_limit;


-- 6. Распределение заказов по категориям
-- Денежные показатели рассчитываются отдельно для каждой валюты.
-- По типам мероприятий
SELECT e.event_type_main, p.currency_code, count(*) AS orders,
       sum(p.tickets_count) AS tickets, sum(p.revenue) AS revenue
FROM afisha.purchases p
JOIN afisha.events e USING (event_id)
GROUP BY e.event_type_main, p.currency_code
ORDER BY orders DESC;
-- По устройствам
SELECT device_type_canonical, currency_code, count(*) AS orders,
       sum(revenue) AS revenue
FROM afisha.purchases
GROUP BY device_type_canonical, currency_code
ORDER BY orders DESC;
-- По валютам
SELECT currency_code, count(*) AS orders, sum(revenue) AS revenue
FROM afisha.purchases
GROUP BY currency_code
ORDER BY orders DESC;
-- По регионам
SELECT r.region_name, p.currency_code, count(*) AS orders,
       sum(p.revenue) AS revenue
FROM afisha.purchases p
JOIN afisha.events e USING (event_id)
JOIN afisha.city c USING (city_id)
JOIN afisha.regions r USING (region_id)
GROUP BY r.region_name, p.currency_code
ORDER BY orders DESC;
-- По сетям кинотеатров (включая «нет»)
SELECT cinema_circuit, count(*) AS orders
FROM afisha.purchases
GROUP BY cinema_circuit
ORDER BY orders DESC;
-- По билетным операторам
SELECT service_name, count(*) AS orders
FROM afisha.purchases
GROUP BY service_name
ORDER BY orders DESC;


-- 7. Статистика выручки и выявление аномалий по валютам
WITH amounts AS (
    SELECT currency_code, revenue
    FROM afisha.purchases
)
SELECT
    currency_code,
    count(*) AS n,
    sum(revenue) AS sum_rev,
    min(revenue) AS min_rev,
    max(revenue) AS max_rev,
    PERCENTILE_DISC(0.5) WITHIN GROUP (ORDER BY revenue) AS median_rev,
    avg(revenue) AS avg_rev,
    stddev(revenue) AS stddev_rev,
    max(revenue) - min(revenue) AS range_rev,
    MODE() WITHIN GROUP (ORDER BY revenue) AS mode_rev
FROM amounts
GROUP BY currency_code
ORDER BY currency_code;

-- Заказы с отрицательной или нулевой выручкой/суммой
SELECT * FROM afisha.purchases WHERE revenue <= 0 OR total <= 0 OR tickets_count <= 0;

-- Десять заказов с наибольшей выручкой в каждой валюте
WITH ranked_orders AS (
    SELECT order_id, user_id, event_id, currency_code, revenue, total,
           tickets_count,
           ROW_NUMBER() OVER (
               PARTITION BY currency_code
               ORDER BY revenue DESC, order_id
           ) AS revenue_rank
    FROM afisha.purchases
    WHERE revenue IS NOT NULL
)
SELECT order_id, user_id, event_id, currency_code, revenue, total, tickets_count
FROM ranked_orders
WHERE revenue_rank <= 10
ORDER BY currency_code, revenue_rank;

-- Аномально много билетов в одном заказе
SELECT order_id, tickets_count, currency_code, revenue
FROM afisha.purchases
ORDER BY tickets_count DESC
LIMIT 10;

SELECT
    currency_code,
    count(*)      AS orders,
    sum(revenue)  AS total_revenue,
    avg(revenue)  AS avg_revenue,
    min(revenue)  AS min_revenue,
    max(revenue)  AS max_revenue
FROM afisha.purchases
WHERE currency_code = 'kzt'
GROUP BY currency_code;

-- 8. Временное распределение заказов
-- Диапазон дат
SELECT min(created_ts_msk) AS min_ts, max(created_ts_msk) AS max_ts, count(*) AS n
FROM afisha.purchases;

-- Распределение по месяцам
SELECT date_trunc('month', created_ts_msk) AS mon, currency_code,
       count(*) AS orders, sum(revenue) AS revenue
FROM afisha.purchases
GROUP BY mon, currency_code
ORDER BY mon, currency_code;

-- Распределение по дням недели (сезонность внутри недели)
SELECT extract(isodow FROM created_ts_msk) AS dow, count(*) AS orders
FROM afisha.purchases
GROUP BY dow
ORDER BY dow;

-- Распределение по часам (пики покупок)
SELECT extract(hour FROM created_ts_msk) AS hr, count(*) AS orders
FROM afisha.purchases
GROUP BY hr
ORDER BY hr;
