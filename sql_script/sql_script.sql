/* ================================================================================
Capstone Project: Workplace Violence Analysis
Script: sql_script.sql
Purpose: Data auditing, cleaning, and establishment-level aggregation using SQLite
================================================================================
*/

-- 1. Initial Data Auditing
-- Check for unique establishments and total record counts
SELECT DISTINCT establishment_name 
FROM odds_security;

SELECT COUNT(*) AS count_establishment
FROM odds_security;

-- 2. Consistency Checks
-- Identify establishments with duplicate IDs or varying names to ensure data integrity
SELECT establishment_name, COUNT(DISTINCT establishment_ID) AS num_ids
FROM odds_security
GROUP BY establishment_name
HAVING COUNT(DISTINCT establishment_ID) > 1;

SELECT establishment_ID, COUNT(DISTINCT establishment_name) AS num_names
FROM odds_security
GROUP BY establishment_ID
HAVING COUNT(DISTINCT establishment_name) > 1;

-- 3. Data Transformation & Standardized Aggregation
-- We create a 'clean_address' unique identifier to handle data entry variations
-- We also define 'is_severe' based on specific OSHA incident outcomes 
CREATE TABLE clean_aggregated_establishments AS
WITH StandardizedData AS (
    SELECT *,
    CASE 
        WHEN incident_outcome IN ('2','3') THEN 1 -- DAFW and DJTR cases
        ELSE 0 
    END AS is_severe,
    LOWER(REPLACE(CONCAT(street_address, city, state),' ','')) AS clean_address
    FROM odds_security
)
SELECT
    clean_address,
    MAX(establishment_name) AS establishment_name,
    MAX(company_name) AS company_name,
    COUNT(*) AS total_injuries,
    SUM(is_severe) AS severe_injuries,
    MAX(annual_average_employees) AS establishment_employees
FROM
    StandardizedData
GROUP BY
    clean_address;

-- 4. Analytical Rate Calculations
-- Calculate injury rates per 100 employees to allow for standardized comparison
-- between different establishment sizes
SELECT
    establishment_name,
    company_name,
    establishment_employees,
    total_injuries,
    severe_injuries,
    -- Calculate rates per 100 employees, avoiding division by zero
    CASE
        WHEN establishment_employees > 0 THEN (total_injuries * 100.0 / establishment_employees)
        ELSE 0
    END AS total_injury_rate,
    CASE
        WHEN establishment_employees > 0 THEN (severe_injuries * 100.0 / establishment_employees)
        ELSE 0
    END AS severe_injury_rate
FROM
    clean_aggregated_establishments
ORDER BY
    total_injury_rate DESC;