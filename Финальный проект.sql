CREATE DATABASE IF NOT EXISTS bank_analysis;
USE bank_analysis;

CREATE TABLE customers (
    Id_client             INT PRIMARY KEY,
    Total_amount          INT,
    Gender                VARCHAR(10),   -- 'M', 'F', NULL = NA
    Age                   FLOAT,         -- есть NULL
    Count_city            INT,
    Response_communcation INT,
    Communication_3month  INT,
    Tenure                INT
);

CREATE TABLE transactions (
    date_new        DATE,
    Id_check        BIGINT,
    ID_client       INT,
    Count_products  DECIMAL(10, 3),
    Sum_payment     DECIMAL(10, 2),
    FOREIGN KEY (ID_client) REFERENCES customers(Id_client)
);

-- Загрузка customers (разделитель ;)
LOAD DATA INFILE 'C:/Users/Семья Ким/Desktop/ДЗ академика/Финальный проект/customer_info.csv'
INTO TABLE customers
CHARACTER SET utf8
FIELDS TERMINATED BY ';'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Id_client, Total_amount, Gender, @age_raw, Count_city,
 Response_communcation, Communication_3month, Tenure)
SET Age = NULLIF(@age_raw, '');

-- Загрузка transactions (разделитель ;, десятичный разделитель ,)
LOAD DATA INFILE '/path/to/transactions_info.csv'
INTO TABLE transactions
CHARACTER SET utf8
FIELDS TERMINATED BY ';'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(@date_raw, Id_check, ID_client, @count_raw, @sum_raw)
SET date_new       = STR_TO_DATE(@date_raw, '%d.%m.%Y'),
    Count_products = REPLACE(@count_raw, ',', '.'),
    Sum_payment    = REPLACE(@sum_raw,   ',', '.');
    
    
    
    
SELECT * FROM customers;
SELECT * FROM transactions;
SELECT COUNT(*) AS totalddd_rows
FROM transactions;
-- ============================================================
-- ЗАПРОС 1: Клиенты с непрерывной историей за год
-- (транзакции каждый месяц, все 12 месяцев без пропусков)
-- средний чек, средняя сумма в месяц, кол-во операций
-- ============================================================

SELECT
    c.Id_client,
    c.Gender,
    c.Age,
    ROUND(AVG(t.Sum_payment), 2)          AS avg_check,
    ROUND(SUM(t.Sum_payment) / 12, 2)     AS avg_monthly_sum,
    COUNT(t.Id_check)                     AS total_transactions
FROM customers c
JOIN transactions t ON c.Id_client = t.ID_client
WHERE t.date_new >= '2015-06-01'
  AND t.date_new <  '2016-06-01'
GROUP BY c.Id_client, c.Gender, c.Age
HAVING COUNT(DISTINCT DATE_FORMAT(t.date_new, '%Y-%m')) = 12
ORDER BY c.Id_client;

-- ============================================================
-- ЗАПРОС 2a: Средняя сумма чека в месяц
-- ============================================================

SELECT
    DATE_FORMAT(date_new, '%Y-%m')   AS month,
    ROUND(AVG(Sum_payment), 2)       AS avg_check
FROM transactions
WHERE date_new >= '2015-06-01'
  AND date_new <  '2016-06-01'
GROUP BY DATE_FORMAT(date_new, '%Y-%m')
ORDER BY month;

-- ============================================================
-- ЗАПРОС 2b: Среднее количество операций в месяц
-- (среднее по клиентам внутри каждого месяца)
-- ============================================================

SELECT
    month,
    ROUND(AVG(tx_count), 2) AS avg_operations_per_client
FROM (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        ID_client,
        COUNT(Id_check)                AS tx_count
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m'), ID_client
) monthly_per_client
GROUP BY month
ORDER BY month;

-- ============================================================
-- ЗАПРОС 2c: Среднее количество клиентов,
-- совершавших операции в месяц
-- ============================================================

SELECT
    ROUND(AVG(clients_in_month), 0) AS avg_active_clients_per_month
FROM (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m')  AS month,
        COUNT(DISTINCT ID_client)       AS clients_in_month
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
) monthly_clients;

-- ============================================================
-- ЗАПРОС 2d: Доля от общего числа операций за год
--            и доля суммы месяца от годовой суммы
-- ============================================================

SELECT
    DATE_FORMAT(date_new, '%Y-%m')                              AS month,
    COUNT(Id_check)                                             AS tx_count,
    ROUND(SUM(Sum_payment), 2)                                  AS monthly_sum,
    ROUND(
        COUNT(Id_check) * 100.0 /
        SUM(COUNT(Id_check)) OVER (), 2
    )                                                           AS pct_of_total_tx_count,
    ROUND(
        SUM(Sum_payment) * 100.0 /
        SUM(SUM(Sum_payment)) OVER (), 2
    )                                                           AS pct_of_total_tx_sum
FROM transactions
WHERE date_new >= '2015-06-01'
  AND date_new <  '2016-06-01'
GROUP BY DATE_FORMAT(date_new, '%Y-%m')
ORDER BY month;

-- ============================================================
-- ЗАПРОС 2e: % соотношение M / F / NA по месяцам
--            и их доля в сумме операций
-- ============================================================

SELECT
    DATE_FORMAT(t.date_new, '%Y-%m')                               AS month,
    COALESCE(c.Gender, 'NA')                                       AS gender,
    COUNT(DISTINCT t.ID_client)                                    AS client_count,
    COUNT(t.Id_check)                                              AS tx_count,
    ROUND(
        COUNT(DISTINCT t.ID_client) * 100.0 /
        SUM(COUNT(DISTINCT t.ID_client)) OVER (
            PARTITION BY DATE_FORMAT(t.date_new, '%Y-%m')
        ), 2
    )                                                              AS pct_clients,
    ROUND(SUM(t.Sum_payment), 2)                                   AS total_sum,
    ROUND(
        SUM(t.Sum_payment) * 100.0 /
        SUM(SUM(t.Sum_payment)) OVER (
            PARTITION BY DATE_FORMAT(t.date_new, '%Y-%m')
        ), 2
    )                                                              AS pct_sum
FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
WHERE t.date_new >= '2015-06-01'
  AND t.date_new <  '2016-06-01'
GROUP BY DATE_FORMAT(t.date_new, '%Y-%m'), COALESCE(c.Gender, 'NA')
ORDER BY month, gender;

-- ============================================================
-- ЗАПРОС 3: Возрастные группы с шагом 10 лет + без данных
-- Итого за период: сумма и кол-во операций, доли
-- Поквартально: средние показатели
-- ============================================================

SELECT
    age_group,
    SUM(tx_count)                                              AS total_tx_count,
    ROUND(SUM(total_sum), 2)                                   AS total_sum,
    ROUND(
        SUM(tx_count) * 100.0 /
        SUM(SUM(tx_count)) OVER (), 2
    )                                                          AS pct_tx_count,
    ROUND(
        SUM(total_sum) * 100.0 /
        SUM(SUM(total_sum)) OVER (), 2
    )                                                          AS pct_sum,
    -- Среднее кол-во операций по кварталам
    ROUND(AVG(CASE WHEN quarter_num = 1 THEN tx_count END), 2) AS avg_q1_tx,
    ROUND(AVG(CASE WHEN quarter_num = 2 THEN tx_count END), 2) AS avg_q2_tx,
    ROUND(AVG(CASE WHEN quarter_num = 3 THEN tx_count END), 2) AS avg_q3_tx,
    ROUND(AVG(CASE WHEN quarter_num = 4 THEN tx_count END), 2) AS avg_q4_tx,
    -- Средняя сумма по кварталам
    ROUND(AVG(CASE WHEN quarter_num = 1 THEN total_sum END), 2) AS avg_q1_sum,
    ROUND(AVG(CASE WHEN quarter_num = 2 THEN total_sum END), 2) AS avg_q2_sum,
    ROUND(AVG(CASE WHEN quarter_num = 3 THEN total_sum END), 2) AS avg_q3_sum,
    ROUND(AVG(CASE WHEN quarter_num = 4 THEN total_sum END), 2) AS avg_q4_sum,
    -- % суммы по кварталам от итога группы
    ROUND(
        SUM(CASE WHEN quarter_num = 1 THEN total_sum ELSE 0 END) * 100.0 /
        NULLIF(SUM(total_sum), 0), 2
    )                                                          AS pct_q1_sum,
    ROUND(
        SUM(CASE WHEN quarter_num = 2 THEN total_sum ELSE 0 END) * 100.0 /
        NULLIF(SUM(total_sum), 0), 2
    )                                                          AS pct_q2_sum,
    ROUND(
        SUM(CASE WHEN quarter_num = 3 THEN total_sum ELSE 0 END) * 100.0 /
        NULLIF(SUM(total_sum), 0), 2
    )                                                          AS pct_q3_sum,
    ROUND(
        SUM(CASE WHEN quarter_num = 4 THEN total_sum ELSE 0 END) * 100.0 /
        NULLIF(SUM(total_sum), 0), 2
    )                                                          AS pct_q4_sum
FROM (
    SELECT
        CASE
            WHEN c.Age IS NULL             THEN 'Нет данных'
            WHEN c.Age BETWEEN 0  AND 9    THEN '0-9'
            WHEN c.Age BETWEEN 10 AND 19   THEN '10-19'
            WHEN c.Age BETWEEN 20 AND 29   THEN '20-29'
            WHEN c.Age BETWEEN 30 AND 39   THEN '30-39'
            WHEN c.Age BETWEEN 40 AND 49   THEN '40-49'
            WHEN c.Age BETWEEN 50 AND 59   THEN '50-59'
            WHEN c.Age BETWEEN 60 AND 69   THEN '60-69'
            WHEN c.Age BETWEEN 70 AND 79   THEN '70-79'
            ELSE '80+'
        END                                        AS age_group,
        QUARTER(t.date_new)                        AS quarter_num,
        COUNT(t.Id_check)                          AS tx_count,
        SUM(t.Sum_payment)                         AS total_sum
    FROM transactions t
    JOIN customers c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY age_group, QUARTER(t.date_new)
) age_quarterly
GROUP BY age_group
ORDER BY
    CASE age_group
        WHEN 'Нет данных' THEN 99
        ELSE CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED)
    END;