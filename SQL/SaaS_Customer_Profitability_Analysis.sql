CREATE DATABASE saas_customer_analysis;

USE saas_customer_analysis;


SHOW TABLES;
DESCRIBE customer_month_metrics;

SELECT GROUP_CONCAT(
    COLUMN_NAME ORDER BY ORDINAL_POSITION
    SEPARATOR ', '
) AS customer_columns
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME = 'customer_level_metrics';


SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME = 'customer_month_metrics'
ORDER BY ORDINAL_POSITION;

SELECT
    (SELECT COUNT(*) FROM customer_level_metrics) AS total_customers,
    (SELECT COUNT(*) FROM customer_month_metrics) AS total_monthly_records;


SELECT
    COUNT(DISTINCT customer_id) AS unique_customers
FROM customer_month_metrics;

SELECT
    COUNT(DISTINCT customer_id) AS unique_customers
FROM customer_level_metrics;


SELECT
    c.customer_id,
    c.customer_name
FROM customer_level_metrics c
LEFT JOIN customer_month_metrics m
    ON c.customer_id = m.customer_id
WHERE m.customer_id IS NULL;

SELECT
    customer_id,
    COUNT(*) AS total_records
FROM customer_level_metrics
GROUP BY customer_id
HAVING COUNT(*) > 1;


USE saas_customer_analysis;

WITH customer_ranking AS
(
    SELECT
        customer_id,
        customer_name,
        plan,
        region,

        monthly_subscription_fee AS MRR,

        monthly_subscription_fee * 12 AS ARR,

        realized_revenue,
        cloud_cost,
        support_cost,
        sla_credits,
        contribution,
        contribution_margin_pct,

        RANK() OVER (
            ORDER BY monthly_subscription_fee * 12 DESC
        ) AS ARR_Rank,

        RANK() OVER (
            ORDER BY contribution DESC
        ) AS Contribution_Rank

    FROM customer_level_metrics
),

final_ranking AS
(
    SELECT *,
        CAST(Contribution_Rank AS SIGNED)
        - CAST(ARR_Rank AS SIGNED) AS Rank_Change

    FROM customer_ranking
)

SELECT *
FROM final_ranking

WHERE Rank_Change >= 15

ORDER BY Rank_Change DESC;


USE saas_customer_analysis;

WITH customer_metrics AS
(
    SELECT
        customer_id,
        customer_name,
        plan,
        region,
        ARR,
        realized_revenue,
        cloud_cost,
        support_cost,
        sla_credits,
        contribution,
        contribution_margin_pct,
        credit_rate_pct,

        (cloud_cost / NULLIF(realized_revenue, 0)) * 100
            AS cloud_cost_pct,

        (support_cost / NULLIF(realized_revenue, 0)) * 100
            AS support_cost_pct

    FROM customer_level_metrics
),

company_average AS
(
    SELECT
        AVG(ARR) AS avg_arr,
        AVG(contribution_margin_pct) AS avg_margin,
        AVG(cloud_cost_pct) AS avg_cloud_cost_pct,
        AVG(support_cost_pct) AS avg_support_cost_pct,
        AVG(credit_rate_pct) AS avg_credit_rate

    FROM customer_metrics
)

SELECT
    c.customer_id,
    c.customer_name,
    c.plan,
    c.region,
    c.ARR,
    c.realized_revenue,
    c.cloud_cost,
    c.support_cost,
    c.sla_credits,
    c.contribution,
    c.contribution_margin_pct,
    c.cloud_cost_pct,
    c.support_cost_pct,
    c.credit_rate_pct,

    CASE
        WHEN c.cloud_cost_pct > a.avg_cloud_cost_pct
         AND c.support_cost_pct > a.avg_support_cost_pct
         AND c.credit_rate_pct > a.avg_credit_rate
            THEN 'Cloud + Support + SLA Credits'

        WHEN c.cloud_cost_pct > a.avg_cloud_cost_pct
         AND c.support_cost_pct > a.avg_support_cost_pct
            THEN 'Cloud + Support'

        WHEN c.cloud_cost_pct > a.avg_cloud_cost_pct
         AND c.credit_rate_pct > a.avg_credit_rate
            THEN 'Cloud + SLA Credits'

        WHEN c.support_cost_pct > a.avg_support_cost_pct
         AND c.credit_rate_pct > a.avg_credit_rate
            THEN 'Support + SLA Credits'

        WHEN c.cloud_cost_pct > a.avg_cloud_cost_pct
            THEN 'Cloud Usage'

        WHEN c.support_cost_pct > a.avg_support_cost_pct
            THEN 'Support Burden'

        WHEN c.credit_rate_pct > a.avg_credit_rate
            THEN 'SLA Credits'

        ELSE 'Other Factors'
    END AS margin_problem

FROM customer_metrics c
CROSS JOIN company_average a

WHERE c.ARR > a.avg_arr
AND c.contribution_margin_pct < a.avg_margin

ORDER BY c.ARR DESC

LIMIT 15;


SELECT
    ROUND(AVG(ARR), 2) AS average_arr,
    ROUND(AVG(contribution_margin_pct), 2) AS average_margin
FROM customer_level_metrics;

SELECT COUNT(*) AS customers_above_average_arr
FROM customer_level_metrics
WHERE ARR > (
    SELECT AVG(ARR)
    FROM customer_level_metrics
);



SELECT
    customer_name,
    ARR,
    contribution_margin_pct,
    cloud_cost,
    support_cost,
    sla_credits
FROM customer_level_metrics
ORDER BY ARR DESC
LIMIT 15;





SELECT
    ROUND(AVG(ARR), 2) AS company_average_ARR,

    ROUND(AVG(contribution_margin_pct), 2)
    AS company_average_margin,

    SUM(
        CASE WHEN ARR > (
            SELECT AVG(ARR)
            FROM customer_level_metrics
        ) THEN 1 ELSE 0 END
    ) AS customers_above_average_ARR,

    SUM(
        CASE WHEN contribution_margin_pct < (
            SELECT AVG(contribution_margin_pct)
            FROM customer_level_metrics
        ) THEN 1 ELSE 0 END
    ) AS customers_below_average_margin

FROM customer_level_metrics;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT customer_id) AS unique_customers,
    SUM(active_users) AS total_active_users,
    ROUND(SUM(compute_hours), 2) AS total_compute_hours,
    ROUND(SUM(cloud_cost), 2) AS total_cloud_cost,
    ROUND(SUM(api_calls), 2) AS total_api_calls
FROM customer_month_metrics;

SELECT
    month_start,
    ROUND(SUM(cloud_cost), 2) AS total_cloud_cost,
    ROUND(AVG(cloud_cost), 2) AS average_cloud_cost,
    ROUND(SUM(compute_hours), 2) AS total_compute_hours,
    SUM(active_users) AS total_active_users
FROM customer_month_metrics
GROUP BY month_start
ORDER BY month_start;

SELECT
    c.customer_name,
    c.plan,
    c.region,
    ROUND(SUM(m.cloud_cost), 2) AS total_cloud_cost,
    ROUND(SUM(m.compute_hours), 2) AS total_compute_hours,
    SUM(m.active_users) AS total_active_users
FROM customer_level_metrics c
JOIN customer_month_metrics m
    ON c.customer_id = m.customer_id
GROUP BY
    c.customer_id,
    c.customer_name,
    c.plan,
    c.region
ORDER BY total_cloud_cost DESC
LIMIT 15;


SELECT
    customer_id,
    ROUND(SUM(cloud_cost), 2) AS total_cloud_cost,
    SUM(active_users) AS total_active_users,
    ROUND(
        SUM(cloud_cost) / NULLIF(SUM(active_users), 0),
        2
    ) AS cloud_cost_per_active_user
FROM customer_month_metrics
GROUP BY customer_id
ORDER BY cloud_cost_per_active_user DESC
LIMIT 15;

SELECT
    c.plan,
    COUNT(DISTINCT c.customer_id) AS total_customers,
    ROUND(SUM(m.cloud_cost), 2) AS total_cloud_cost,
    ROUND(AVG(m.cloud_cost), 2) AS average_cloud_cost,
    ROUND(SUM(m.compute_hours), 2) AS total_compute_hours
FROM customer_level_metrics c
JOIN customer_month_metrics m
    ON c.customer_id = m.customer_id
GROUP BY c.plan
ORDER BY total_cloud_cost DESC;


SELECT
    plan,
    COUNT(*) AS total_customers,
    ROUND(SUM(ARR), 2) AS total_ARR,
    ROUND(SUM(realized_revenue), 2) AS total_revenue,
    ROUND(SUM(cloud_cost), 2) AS total_cloud_cost,
    ROUND(SUM(support_cost), 2) AS total_support_cost,
    ROUND(SUM(contribution), 2) AS total_contribution,
    ROUND(AVG(contribution_margin_pct), 2) AS avg_margin_pct
FROM customer_level_metrics
GROUP BY plan
ORDER BY total_contribution DESC;

SELECT
    customer_name,
    plan,
    region,
    ROUND(ARR, 2) AS ARR,
    ROUND(realized_revenue, 2) AS revenue,
    ROUND(contribution, 2) AS contribution,
    ROUND(contribution_margin_pct, 2) AS margin_pct
FROM customer_level_metrics
WHERE ARR > (
    SELECT AVG(ARR)
    FROM customer_level_metrics
)
AND contribution_margin_pct < (
    SELECT AVG(contribution_margin_pct)
    FROM customer_level_metrics
)
ORDER BY ARR DESC;

SELECT
    customer_name,
    plan,
    region,
    ROUND(realized_revenue, 2) AS revenue,
    ROUND(cloud_cost, 2) AS cloud_cost,
    ROUND(support_cost, 2) AS support_cost,
    ROUND(sla_credits, 2) AS sla_credits,
    ROUND(contribution, 2) AS contribution,
    ROUND(contribution_margin_pct, 2) AS margin_pct
FROM customer_level_metrics
WHERE contribution < 0
ORDER BY contribution ASC;

SELECT
    plan,
    COUNT(*) AS total_loss_customers,
    ROUND(SUM(contribution), 2) AS total_loss,
    ROUND(AVG(contribution), 2) AS average_loss
FROM customer_level_metrics
WHERE contribution < 0
GROUP BY plan
ORDER BY total_loss ASC;

SELECT
    customer_id,
    customer_name,
    plan,
    region,
    ARR,
    realized_revenue,
    cloud_cost,
    support_cost,
    sla_credits,
    contribution,
    contribution_margin_pct
FROM customer_level_metrics
WHERE contribution < 0
ORDER BY contribution ASC;


SELECT
    COUNT(*) AS loss_customers,

    ROUND(SUM(realized_revenue), 2) AS total_revenue,

    ROUND(SUM(cloud_cost), 2) AS total_cloud_cost,

    ROUND(SUM(support_cost), 2) AS total_support_cost,

    ROUND(SUM(sla_credits), 2) AS total_sla_credits,

    ROUND(SUM(contribution), 2) AS total_contribution

FROM customer_level_metrics
WHERE contribution < 0;


SELECT
    customer_id,
    customer_name,
    plan,
    region,
    realized_revenue,
    support_cost,
    cloud_cost,
    contribution
FROM customer_level_metrics
WHERE contribution < 0
ORDER BY support_cost DESC;


SELECT
    customer_name,
    plan,
    realized_revenue,
    support_cost,

    ROUND(
        support_cost / NULLIF(realized_revenue, 0) * 100,
        2
    ) AS support_cost_pct,

    contribution
FROM customer_level_metrics
WHERE contribution < 0
ORDER BY support_cost_pct DESC;


SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME IN (
    'customer_level_metrics',
    'customer_month_metrics'
)
ORDER BY TABLE_NAME, ORDINAL_POSITION;

SELECT
    TABLE_NAME,
    GROUP_CONCAT(COLUMN_NAME ORDER BY ORDINAL_POSITION SEPARATOR ', ') AS columns
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME IN (
    'customer_level_metrics',
    'customer_month_metrics'
)
GROUP BY TABLE_NAME;

SELECT
    TABLE_NAME,
    COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME IN (
    'customer_level_metrics',
    'customer_month_metrics'
)
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- Q1: ARR Rank vs Customer Value Rank

WITH customer_ranking AS (
    SELECT
        customer_id,
        customer_name,
        plan,
        region,

        monthly_subscription_fee AS MRR,

        monthly_subscription_fee * 12 AS ARR,

        realized_revenue,
        cloud_cost,
        support_cost,
        sla_credits,
        contribution,
        contribution_margin_pct,

        RANK() OVER (
            ORDER BY monthly_subscription_fee * 12 DESC
        ) AS ARR_rank,

        RANK() OVER (
            ORDER BY contribution DESC
        ) AS contribution_rank

    FROM customer_level_metrics
)

SELECT
    customer_name,
    plan,
    region,
    ROUND(MRR, 2) AS MRR,
    ROUND(ARR, 2) AS ARR,
    ROUND(realized_revenue, 2) AS realized_revenue,
    ROUND(cloud_cost, 2) AS cloud_cost,
    ROUND(support_cost, 2) AS support_cost,
    ROUND(sla_credits, 2) AS sla_credits,
    ROUND(contribution, 2) AS contribution,
    ROUND(contribution_margin_pct, 2) AS contribution_margin_pct,

    ARR_rank,
    contribution_rank,

    CAST(contribution_rank AS SIGNED)
    - CAST(ARR_rank AS SIGNED) AS rank_change

FROM customer_ranking

WHERE
    CAST(contribution_rank AS SIGNED)
    - CAST(ARR_rank AS SIGNED) >= 15

ORDER BY rank_change DESC;


-- Q2: High Revenue, Low Margin Paradox

WITH customer_metrics AS (
    SELECT
        customer_id,
        customer_name,
        plan,
        region,

        monthly_subscription_fee * 12 AS ARR,

        realized_revenue,
        cloud_cost,
        support_cost,
        sla_credits,
        contribution,
        contribution_margin_pct

    FROM customer_level_metrics
),

company_averages AS (
    SELECT
        AVG(ARR) AS avg_ARR,
        AVG(contribution_margin_pct) AS avg_margin
    FROM customer_metrics
)

SELECT
    c.customer_name,
    c.plan,
    c.region,

    ROUND(c.ARR, 2) AS ARR,

    ROUND(c.realized_revenue, 2) AS realized_revenue,

    ROUND(c.contribution, 2) AS contribution,

    ROUND(c.contribution_margin_pct, 2) AS contribution_margin_pct,

    ROUND(
        c.cloud_cost / NULLIF(c.realized_revenue, 0) * 100,
        2
    ) AS cloud_cost_pct,

    ROUND(
        c.support_cost / NULLIF(c.realized_revenue, 0) * 100,
        2
    ) AS support_cost_pct,

    ROUND(c.sla_credits, 2) AS sla_credits,

    ROUND(a.avg_ARR, 2) AS company_avg_ARR,

    ROUND(a.avg_margin, 2) AS company_avg_margin

FROM customer_metrics c

CROSS JOIN company_averages a

WHERE
    c.ARR > a.avg_ARR
    AND c.contribution_margin_pct < a.avg_margin

ORDER BY c.ARR DESC

LIMIT 15;


SELECT
    CASE
        WHEN compute_utilization_pct < 60
            THEN 'Underutilized'
        WHEN compute_utilization_pct <= 100
            THEN 'Normal'
        ELSE 'Heavy Usage'
    END AS usage_group,

    COUNT(DISTINCT customer_id) AS customers,

    ROUND(AVG(realized_revenue), 2) AS average_revenue,

    ROUND(SUM(overage_revenue), 2) AS total_overage_revenue,

    ROUND(AVG(cloud_cost), 2) AS average_cloud_cost,

    ROUND(SUM(contribution), 2) AS total_contribution,

    ROUND(
        SUM(contribution) /
        NULLIF(SUM(realized_revenue), 0) * 100,
        2
    ) AS contribution_margin_pct,

    ROUND(AVG(seat_adoption_pct), 2)
        AS average_seat_adoption_pct

FROM customer_month_metrics

GROUP BY usage_group

ORDER BY FIELD(
    usage_group,
    'Underutilized',
    'Normal',
    'Heavy Usage'
);

WITH customer_usage AS (
    SELECT
        customer_id,
        ROUND(AVG(active_users), 2) AS average_active_users
    FROM customer_month_metrics
    GROUP BY customer_id
),

customer_base AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.plan,
        c.region,
        c.monthly_subscription_fee * 12 AS ARR,
        c.contracted_seats,
        c.seat_adoption_pct,
        u.average_active_users,
        c.contribution,
        c.realized_revenue,
        c.renewal_date,
        c.account_status,

        ROUND(
            c.contribution /
            NULLIF(c.realized_revenue, 0) * 100,
            2
        ) AS contribution_margin_pct

    FROM customer_level_metrics c
    LEFT JOIN customer_usage u
        ON c.customer_id = u.customer_id
),

arr_ordered AS (
    SELECT
        ARR,
        ROW_NUMBER() OVER (ORDER BY ARR) AS rn,
        COUNT(*) OVER () AS total_rows
    FROM customer_base
),

seat_ordered AS (
    SELECT
        seat_adoption_pct,
        ROW_NUMBER() OVER (ORDER BY seat_adoption_pct) AS rn,
        COUNT(*) OVER () AS total_rows
    FROM customer_base
),

medians AS (
    SELECT
        (SELECT AVG(ARR)
         FROM arr_ordered
         WHERE rn IN (
             FLOOR((total_rows + 1) / 2),
             FLOOR((total_rows + 2) / 2)
         )) AS median_ARR,

        (SELECT AVG(seat_adoption_pct)
         FROM seat_ordered
         WHERE rn IN (
             FLOOR((total_rows + 1) / 2),
             FLOOR((total_rows + 2) / 2)
         )) AS median_adoption
)

SELECT
    c.customer_name,
    ROUND(c.ARR, 2) AS ARR,
    c.contracted_seats,
    c.average_active_users,
    ROUND(c.seat_adoption_pct, 2) AS seat_adoption_pct,
    c.contribution_margin_pct,
    c.renewal_date,
    c.account_status

FROM customer_base c
CROSS JOIN medians m

WHERE c.ARR > m.median_ARR
  AND c.seat_adoption_pct < m.median_adoption
  AND c.renewal_date >= CURDATE()

ORDER BY c.ARR DESC

LIMIT 10;




SELECT COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'saas_customer_analysis'
AND TABLE_NAME = 'customer_level_metrics'
AND (
    COLUMN_NAME LIKE '%incident%'
    OR COLUMN_NAME LIKE '%support%'
    OR COLUMN_NAME LIKE '%escalat%'
);






WITH customer_base AS (
    SELECT
        customer_id,
        customer_name,
        plan,
        region,
        monthly_subscription_fee * 12 AS ARR,
        contribution,
        contribution_margin_pct,
        total_incidents,
        critical_high_incidents,
        support_hours_per_user,
        support_cost,
        escalation_rate_pct

    FROM customer_level_metrics
),

support_ranked AS (
    SELECT *,
        NTILE(5) OVER (
            ORDER BY support_cost DESC
        ) AS support_cost_group
    FROM customer_base
),

arr_ordered AS (
    SELECT
        ARR,
        ROW_NUMBER() OVER (ORDER BY ARR) AS rn,
        COUNT(*) OVER () AS total_rows
    FROM customer_base
),

contribution_ordered AS (
    SELECT
        contribution,
        ROW_NUMBER() OVER (ORDER BY contribution) AS rn,
        COUNT(*) OVER () AS total_rows
    FROM customer_base
),

medians AS (
    SELECT
        (
            SELECT AVG(ARR)
            FROM arr_ordered
            WHERE rn IN (
                FLOOR((total_rows + 1) / 2),
                FLOOR((total_rows + 2) / 2)
            )
        ) AS median_ARR,

        (
            SELECT AVG(contribution)
            FROM contribution_ordered
            WHERE rn IN (
                FLOOR((total_rows + 1) / 2),
                FLOOR((total_rows + 2) / 2)
            )
        ) AS median_contribution
)

SELECT
    s.customer_name,
    s.plan,
    s.region,
    ROUND(s.ARR, 2) AS ARR,
    s.total_incidents,
    s.critical_high_incidents,
    ROUND(s.support_hours_per_user, 2) AS support_hours_per_user,
    ROUND(s.support_cost, 2) AS support_cost,
    ROUND(s.escalation_rate_pct, 2) AS escalation_rate_pct,
    ROUND(s.contribution, 2) AS contribution,
    ROUND(s.contribution_margin_pct, 2)
        AS contribution_margin_pct

FROM support_ranked s
CROSS JOIN medians m

WHERE s.support_cost_group = 1
  AND s.ARR > m.median_ARR
  AND s.contribution < m.median_contribution

ORDER BY s.support_cost DESC;





WITH monthly_usage AS (
    SELECT
        customer_id,
        AVG(compute_utilization_pct) AS avg_compute_utilization_pct
    FROM customer_month_metrics
    GROUP BY customer_id
),

plan_metrics AS (
    SELECT
        c.plan,

        COUNT(DISTINCT c.customer_id) AS total_customers,

        SUM(c.monthly_subscription_fee * 12) AS total_ARR,

        ROUND(AVG(c.seat_adoption_pct), 2)
            AS avg_seat_adoption_pct,

        ROUND(AVG(u.avg_compute_utilization_pct), 2)
            AS avg_compute_utilization_pct,

        SUM(c.realized_revenue) AS realized_revenue,

        SUM(c.cloud_cost) AS cloud_cost,

        SUM(c.support_cost) AS support_cost,

        SUM(c.contribution) AS contribution,

        ROUND(AVG(c.contribution_margin_pct), 2)
            AS simple_avg_customer_margin,

        ROUND(
            SUM(c.contribution) /
            NULLIF(SUM(c.realized_revenue), 0) * 100,
            2
        ) AS revenue_weighted_margin

    FROM customer_level_metrics c

    LEFT JOIN monthly_usage u
        ON c.customer_id = u.customer_id

    GROUP BY c.plan
)

SELECT *
FROM plan_metrics
ORDER BY total_ARR DESC;

WITH portfolio AS (
    SELECT
        AVG(seat_adoption_pct) AS avg_adoption,
        AVG(contribution_margin_pct) AS avg_margin,
        AVG(support_cost) AS avg_support_cost,
        AVG(compute_utilization_pct) AS avg_utilization,
        AVG(cloud_cost / NULLIF(realized_revenue, 0))
            AS avg_cloud_intensity,
        AVG(sla_credits) AS avg_sla_credits
    FROM customer_level_metrics
),

arr_ranked AS (
    SELECT
        ARR,
        ROW_NUMBER() OVER (ORDER BY ARR) AS rn,
        COUNT(*) OVER () AS total_rows
    FROM customer_level_metrics
),

median_arr AS (
    SELECT AVG(ARR) AS median_arr
    FROM arr_ranked
    WHERE rn IN (
        FLOOR((total_rows + 1) / 2),
        FLOOR((total_rows + 2) / 2)
    )
),

customer_data AS (
    SELECT
        c.*,
        c.cloud_cost /
            NULLIF(c.realized_revenue, 0)
            AS cloud_cost_intensity,

        p.avg_adoption,
        p.avg_margin,
        p.avg_support_cost,
        p.avg_utilization,
        p.avg_cloud_intensity,
        p.avg_sla_credits,
        m.median_arr

    FROM customer_level_metrics c
    CROSS JOIN portfolio p
    CROSS JOIN median_arr m
)

SELECT
    customer_id,
    customer_name,
    plan,
    region,
    ARR,
    seat_adoption_pct,
    compute_utilization_pct,
    contribution_margin_pct,
    support_cost,
    sla_credits,
    renewal_date,

    CASE

        WHEN contribution_margin_pct < avg_margin
         AND (
             support_cost > avg_support_cost
             OR sla_credits > avg_sla_credits
         )
        THEN 'Value Destroying'

        WHEN compute_utilization_pct > avg_utilization
         AND contribution_margin_pct < avg_margin
         AND cloud_cost_intensity > avg_cloud_intensity
        THEN 'Reprice'

        WHEN seat_adoption_pct < avg_adoption
         AND ARR > median_arr
         AND renewal_date BETWEEN CURDATE()
             AND DATE_ADD(CURDATE(), INTERVAL 90 DAY)
        THEN 'Customer Success Intervention'

        WHEN seat_adoption_pct > avg_adoption
         AND contribution_margin_pct > avg_margin
         AND support_cost < avg_support_cost
        THEN 'Expand'

        ELSE 'Monitor'

    END AS customer_classification

FROM customer_data
ORDER BY ARR DESC;

DROP TABLE IF EXISTS saas_customer_health;

CREATE TABLE saas_customer_health AS

WITH monthly_usage AS (
    SELECT
        customer_id,
        AVG(compute_utilization_pct) AS compute_utilization_pct
    FROM customer_month_metrics
    GROUP BY customer_id
),

portfolio AS (
    SELECT
        AVG(seat_adoption_pct) AS avg_adoption,
        AVG(contribution_margin_pct) AS avg_margin,
        AVG(support_cost) AS avg_support_cost,
        AVG(compute_utilization_pct) AS avg_utilization,
        AVG(cloud_cost / NULLIF(realized_revenue, 0))
            AS avg_cloud_intensity,
        AVG(sla_credits) AS avg_sla_credits
    FROM customer_level_metrics
),

-- Calculate company median ARR
arr_median AS (
    SELECT
        AVG(ARR) AS median_ARR
    FROM (
        SELECT
            ARR,
            ROW_NUMBER() OVER (ORDER BY ARR) AS rn,
            COUNT(*) OVER () AS total_rows
        FROM customer_level_metrics
    ) median_data
    WHERE rn IN (
        FLOOR((total_rows + 1) / 2),
        FLOOR((total_rows + 2) / 2)
    )
),

customer_base AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.plan,
        c.region,
        c.ARR,
        c.realized_revenue,
        c.cloud_cost,
        c.support_cost,
        c.sla_credits,
        c.contribution,
        c.contribution_margin_pct,
        c.seat_adoption_pct,

        COALESCE(
            u.compute_utilization_pct,
            c.compute_utilization_pct
        ) AS compute_utilization_pct,

        c.support_hours_per_user,

        ROUND(
            c.sla_credits /
            NULLIF(c.realized_revenue, 0) * 100,
            2
        ) AS credit_rate_pct,

        c.renewal_date,

        c.cloud_cost /
            NULLIF(c.realized_revenue, 0)
            AS cloud_cost_intensity

    FROM customer_level_metrics c

    LEFT JOIN monthly_usage u
        ON c.customer_id = u.customer_id
),

ranked AS (
    SELECT
        b.*,

        RANK() OVER (
            ORDER BY b.ARR DESC
        ) AS ARR_rank,

        RANK() OVER (
            ORDER BY b.contribution DESC
        ) AS contribution_rank,

        p.avg_adoption,
        p.avg_margin,
        p.avg_support_cost,
        p.avg_utilization,
        p.avg_cloud_intensity,
        p.avg_sla_credits,

        am.median_ARR

    FROM customer_base b

    CROSS JOIN portfolio p

    CROSS JOIN arr_median am
)

SELECT
    customer_id,
    customer_name,
    plan,
    region,
    ARR,
    realized_revenue,
    cloud_cost,
    support_cost,
    sla_credits,
    contribution,
    contribution_margin_pct,
    seat_adoption_pct,
    compute_utilization_pct,
    support_hours_per_user,
    credit_rate_pct,

    ARR_rank,
    contribution_rank,

    CAST(contribution_rank AS SIGNED)
      - CAST(ARR_rank AS SIGNED) AS rank_change,

    CASE

        WHEN contribution_margin_pct < avg_margin
         AND (
             support_cost > avg_support_cost
             OR sla_credits > avg_sla_credits
         )
        THEN 'Value Destroying'

        WHEN compute_utilization_pct > avg_utilization
         AND contribution_margin_pct < avg_margin
         AND cloud_cost_intensity > avg_cloud_intensity
        THEN 'Reprice'

        WHEN seat_adoption_pct < avg_adoption
         AND ARR > median_ARR
         AND renewal_date BETWEEN CURDATE()
             AND DATE_ADD(CURDATE(), INTERVAL 90 DAY)
        THEN 'Customer Success Intervention'

        WHEN seat_adoption_pct > avg_adoption
         AND contribution_margin_pct > avg_margin
         AND support_cost < avg_support_cost
        THEN 'Expand'

        ELSE 'Monitor'

    END AS customer_classification

FROM ranked;

SELECT *
FROM saas_customer_health;


SELECT
    customer_classification,
    COUNT(*) AS total_customers
FROM saas_customer_health
GROUP BY customer_classification
ORDER BY total_customers DESC;