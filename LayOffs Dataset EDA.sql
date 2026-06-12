-- Layoffs Dataset -- Exploratory Data Analysis
-- MySQL 8.0
-- Working off the cleaned table: layoffs_staging2


SELECT *
FROM layoffs_staging2;


-- -------------------------------------------------------
-- just getting a feel for the data first
-- -------------------------------------------------------

-- what's the range of the data
SELECT MIN(`date`), MAX(`date`)
FROM layoffs_staging2;

-- largest single layoff event
SELECT MAX(total_laid_off)
FROM layoffs_staging2;

-- companies that laid off 100% of their staff
-- these essentially shut down completely
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY total_laid_off DESC;

-- which of those had the most funding before going under
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY funds_raised_millions DESC;

-- Britishvolt raised $2.4 billion and still shut down. that's wild


-- -------------------------------------------------------
-- company level
-- -------------------------------------------------------

-- total layoffs per company across all events
SELECT company, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY company
ORDER BY 2 DESC;

-- amazon at the top with 18k, then google, meta etc

-- which companies raised the most money overall
SELECT company, SUM(funds_raised_millions) AS total_funds
FROM layoffs_staging2
GROUP BY company
ORDER BY 2 DESC;


-- -------------------------------------------------------
-- industry level
-- -------------------------------------------------------

SELECT industry, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY industry
ORDER BY 2 DESC;

-- consumer and retail took the biggest hits
-- crypto gets a lot of press but it's not even top 5 here


-- -------------------------------------------------------
-- country level
-- -------------------------------------------------------

SELECT country, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY country
ORDER BY 2 DESC;

-- US is way ahead, roughly 7x India in second place


-- -------------------------------------------------------
-- time based -- looking at trends by year and month
-- -------------------------------------------------------

-- by year
SELECT YEAR(`date`), SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY YEAR(`date`)
ORDER BY 1 ASC;

-- 2021 was actually the quietest year
-- 2022 was the peak -- post pandemic correction kicking in

-- by month (YYYY-MM format so it sorts correctly)
SELECT SUBSTRING(`date`, 1, 7) AS `month`, SUM(total_laid_off)
FROM layoffs_staging2
WHERE SUBSTRING(`date`, 1, 7) IS NOT NULL
GROUP BY `month`
ORDER BY 1 ASC;


-- rolling total by month -- nice way to see cumulative impact over time

WITH Rolling_Total AS
(
SELECT SUBSTRING(`date`, 1, 7) AS `month`, SUM(total_laid_off) AS total_off
FROM layoffs_staging2
WHERE SUBSTRING(`date`, 1, 7) IS NOT NULL
GROUP BY `month`
ORDER BY 1 ASC
)
SELECT `month`, total_off,
SUM(total_off) OVER(ORDER BY `month`) AS rolling_total
FROM Rolling_Total;


-- -------------------------------------------------------
-- company layoffs broken down by year
-- -------------------------------------------------------

SELECT company, YEAR(`date`) AS years, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY company, YEAR(`date`)
ORDER BY 3 DESC;

-- who were the top 5 companies laying off people each year?

WITH Company_Year AS
(
SELECT company, YEAR(`date`) AS years, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY company, YEAR(`date`)
),
Company_Year_Rank AS
(
SELECT *,
DENSE_RANK() OVER(PARTITION BY years ORDER BY total_laid_off DESC) AS ranking
FROM Company_Year
WHERE years IS NOT NULL
)
SELECT *
FROM Company_Year_Rank
WHERE ranking <= 5
ORDER BY years, ranking;

-- interesting that Uber and Booking.com were the biggest names in 2020
-- then by 2022 and 2023 it flips to the big tech companies like Meta, Amazon, Google
