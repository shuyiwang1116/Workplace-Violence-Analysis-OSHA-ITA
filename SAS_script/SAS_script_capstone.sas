/* ================================================================================
Capstone Project: Workplace Violence Analysis (RNs vs Security Guards)
Script: SAS_script.sas
Purpose: Data cleaning, regional categorization, and multivariable log-binomial 
         regression using OSHA ITA Case Detail Data (2023-2024).
================================================================================
*/

/* 1. DATA IMPORT & INITIAL FILTERING */
FILENAME case2023 '/home/u64140647/ITA/case data/ITA Case Detail Data 2023 through 12-31-2023.csv';
FILENAME case2024 '/home/u64140647/ITA/case data/ITA Case Detail Data 2024 through 04-30-2025.csv';

PROC IMPORT DATAFILE=case2023 DBMS=CSV OUT=WORK.case2023; GETNAMES=YES; RUN;
PROC IMPORT DATAFILE=case2024 DBMS=CSV OUT=WORK.case2024; GETNAMES=YES; RUN;

/* 2. DATA CLEANING PIPELINE (Applied to both years) */
/* Criteria: Filter for General Hospitals (NAICS 622110), exclude entry errors, 
   and remove death outcomes. */
%macro clean_year(year);
    DATA case&year._clean;
        SET case&year;
        WHERE naics_code=622110;
        
        /* Exclude data entry errors and fatalities */
        IF annual_average_employees < 25000 AND 
           500 <= (total_hours_worked / annual_average_employees) < 8760 AND 
           incident_outcome NE 1;

        /* Categorize Establishment Size */
        LENGTH size_cat $10;
        IF annual_average_employees < 100 THEN size_cat="1";
        ELSE IF 100 <= annual_average_employees < 1250 THEN size_cat="Small";
        ELSE IF 1250 <= annual_average_employees < 2250 THEN size_cat="Medium";
        ELSE IF 2250 <= annual_average_employees < 4000 THEN size_cat="Large";
        ELSE size_cat="Very Large";
        
        IF size_cat NE "1"; /* Final establishment size exclusion  */

        /* Occupation Selection  */
        IF soc_code IN ("33-9032", "29-1141"); 
        
        /* Workplace Violence Keyword Identification  */
        full_description = CATX(' ', new_nar_what_happened, NEW_INCIDENT_DESCRIPTION, new_nar_object_substance);
        IF FINDW(full_description, 'assault', ' ', 'i') > 0 OR
           FINDW(full_description, 'attack', ' ', 'i') > 0 OR
           FINDW(full_description, 'hit', ' ', 'i') > 0 OR
           FINDW(full_description, 'punch', ' ', 'i') > 0 OR
           FINDW(full_description, 'kicked', ' ', 'i') > 0 OR
           FINDW(full_description, 'violent', ' ', 'i') > 0 OR
           FINDW(full_description, 'combative', ' ', 'i') > 0;
           
        /* Exclude Sexual Assault */
        IF INDEX(UPCASE(full_description), 'SEXUAL') > 0 THEN DELETE;
    RUN;
%mend clean_year;

%clean_year(2023);
%clean_year(2024);

/* 3. DATA MERGING & FEATURE ENGINEERING */
DATA all_cases;
    SET case2023_clean case2024_clean;
    
    /* Regional Categorization based on US Census  */
    IF state IN ('CT', 'ME', 'MA', 'NH', 'NJ', 'NY', 'PA', 'RI', 'VT') THEN REGION = 'NORTHEAST';
    ELSE IF state IN ('IA', 'IL', 'IN', 'KS', 'MI', 'MN', 'MO', 'ND', 'NE', 'OH', 'SD', 'WI') THEN REGION = 'MIDWEST';
    ELSE IF state IN ('AL', 'AR', 'DC', 'DE', 'FL', 'GA', 'KY', 'LA', 'MD', 'MS', 'NC', 'OK', 'SC', 'TN', 'TX', 'VA', 'WV') THEN REGION = 'SOUTH';
    ELSE REGION = 'WEST';

    /* Define Severe Injury Cutoff (DART >= 30 days)  */
    DART = dafw_num_away + djtr_num_tr;
    IF DART >= 30 THEN severe_NEW_30 = 1;
    ELSE severe_NEW_30 = 0;
RUN;

/* 4. STATISTICAL MODELING */
/* Multivariable Log-Binomial Regression for Risk Ratios  */
PROC GENMOD DATA=all_cases DESCENDING;
    CLASS Region(ref='WEST') size_cat(ref='Small') year_filing_for(ref='2023') soc_description(ref='Security Guards') / PARAM=REF;
    MODEL severe_NEW_30 = Region size_cat year_filing_for soc_description / DIST=BINOMIAL LINK=LOG;
    
    /* Risk Ratio Estimations  */
    ESTIMATE 'RR RN vs SG' soc_description 1 / EXP;
    ESTIMATE 'RR Midwest vs West' Region 1 0 0 / EXP;
    ESTIMATE 'RR Northeast vs West' Region 0 1 0 / EXP;
    ESTIMATE 'RR South vs West' Region 0 0 1 / EXP;
RUN;