-- Layoffs Dataset -- Data Cleaning
-- MySQL 8.0
-- Dataset : layoffs.csv
-- Columns : company, location, industry, total_laid_off, percentage_laid_off, date, stage, country, funds_raised_millions


-- -------------------------------------------------------
-- Step 1 : create a staging table so the raw data stays untouched
-- -------------------------------------------------------

CREATE TABLE layoffs_staging
LIKE layoffs;

INSERT INTO layoffs_staging
SELECT *
FROM layoffs;

SELECT * FROM layoffs_staging;


-- -------------------------------------------------------
-- Step 2 : find and remove duplicate rows
-- -------------------------------------------------------

-- first let's see if there are any duplicates at all
-- using row_number to flag rows that appear more than once

SELECT *,
ROW_NUMBER() OVER(
    PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions
) AS row_num
FROM layoffs_staging;

-- wrap it in a CTE so we can filter on row_num
WITH duplicate_cte AS
(
SELECT *,
ROW_NUMBER() OVER(
    PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions
) AS row_num
FROM layoffs_staging
)
SELECT *
FROM duplicate_cte
WHERE row_num > 1;

-- let's spot check one of them to confirm it's actually a duplicate
SELECT *
FROM layoffs_staging
WHERE company = 'Cazoo';

-- confirmed. now we need to delete them.
-- can't delete directly from a CTE in MySQL, so we'll create a second staging table with row_num included

CREATE TABLE layoffs_staging2 (
  company                text,
  location               text,
  industry               text,
  total_laid_off         int DEFAULT NULL,
  percentage_laid_off    text,
  `date`                 text,
  stage                  text,
  country                text,
  funds_raised_millions  int DEFAULT NULL,
  row_num                int
);

INSERT INTO layoffs_staging2
SELECT *,
ROW_NUMBER() OVER(
    PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions
) AS row_num
FROM layoffs_staging;

-- check it looks right before deleting
SELECT *
FROM layoffs_staging2
WHERE row_num > 1;

DELETE
FROM layoffs_staging2
WHERE row_num > 1;

-- verify they're gone
SELECT *
FROM layoffs_staging2
WHERE row_num > 1;


-- -------------------------------------------------------
-- Step 3 : standardise the data
-- -------------------------------------------------------

SELECT *
FROM layoffs_staging2;


-- 3a. trim whitespace from company names
-- noticed a few names had a leading space

SELECT company, TRIM(company)
FROM layoffs_staging2;

UPDATE layoffs_staging2
SET company = TRIM(company);


-- 3b. fix inconsistent industry names
-- crypto has 3 different spellings: 'Crypto', 'Crypto Currency', 'CryptoCurrency'

SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY 1;

SELECT *
FROM layoffs_staging2
WHERE industry LIKE 'Crypto%';

UPDATE layoffs_staging2
SET industry = 'Crypto'
WHERE industry LIKE 'Crypto%';

-- double check
SELECT DISTINCT industry
FROM layoffs_staging2
WHERE industry LIKE 'Crypto%';


-- 3c. check other columns for similar issues

SELECT DISTINCT stage
FROM layoffs_staging2
ORDER BY 1;

-- stages look fine

SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY 1;

-- noticed 'United States' and 'United States.' (with a trailing period)

SELECT DISTINCT country, TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2
ORDER BY 1;

UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM country)
WHERE country LIKE 'United States%';


-- 3d. fix the date column -- it's stored as text in MM/DD/YYYY format

SELECT `date`
FROM layoffs_staging2;

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');

-- now change the column type from text to proper DATE
ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE;

-- verify
SELECT `date`
FROM layoffs_staging2;


-- -------------------------------------------------------
-- Step 4 : deal with null and blank values
-- -------------------------------------------------------

-- let's look at what's null overall
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;

-- these rows have no layoff numbers at all -- not very useful
-- we'll come back to these


-- 4a. look at nulls in the industry column specifically

SELECT *
FROM layoffs_staging2
WHERE industry IS NULL
OR industry = '';

-- checking if those companies appear elsewhere in the data with a known industry
-- if so we can fill it in

SELECT *
FROM layoffs_staging2
WHERE company = 'Airbnb';

-- Airbnb shows up in another row with industry = 'Travel', so we can populate it

-- first let's set blanks to NULL so the join is cleaner
UPDATE layoffs_staging2
SET industry = NULL
WHERE industry = '';

-- now self join to fill nulls where the same company has the answer somewhere else
SELECT t1.industry, t2.industry
FROM layoffs_staging2 t1
JOIN layoffs_staging2 t2
    ON t1.company = t2.company
    AND t1.location = t2.location
WHERE t1.industry IS NULL
AND t2.industry IS NOT NULL;

UPDATE layoffs_staging2 t1
JOIN layoffs_staging2 t2
    ON t1.company = t2.company
    AND t1.location = t2.location
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
AND t2.industry IS NOT NULL;

-- check if any industry nulls are left
SELECT *
FROM layoffs_staging2
WHERE industry IS NULL;

-- there's one company ('Bally's Interactive') with no other rows to pull from
-- nothing we can do there without external data, leaving it as null


-- 4b. rows where both total_laid_off and percentage_laid_off are null
-- these give us nothing to work with so we'll remove them

SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;

DELETE
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;


-- -------------------------------------------------------
-- Step 5 : drop the row_num column -- we don't need it anymore
-- -------------------------------------------------------

ALTER TABLE layoffs_staging2
DROP COLUMN row_num;


-- final check -- this is our clean table
SELECT *
FROM layoffs_staging2;
