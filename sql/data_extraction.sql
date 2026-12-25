SELECT
    user_id,
    device_type_canonical,
    order_id,
    created_dt_msk AS order_dt,
    created_ts_msk AS order_ts,
    currency_code,
    revenue,
    tickets_count,
    event_id,
    event_type_main,
    service_name,
    region_name,
    city_name
FROM afisha.purchases
JOIN afisha.events USING (event_id)
JOIN afisha.city USING (city_id)
JOIN afisha.regions USING (region_id)
WHERE device_type_canonical IN ('mobile', 'desktop')
    AND event_type_main != 'фильм';