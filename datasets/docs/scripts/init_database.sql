/* =====================================================================
   COVID-19 DATA EXPLORATION PROJECT
   Skills : Joins, CTEs, Temp Tables, Window Functions, Aggregates,
            Views, Data Type Conversion
   ===================================================================== */

USE porfolio_project;



DESCRIBE coviddeaths_;         
DESCRIBE covidvaccinations;

SELECT * FROM coviddeaths_ LIMIT 20;


SET SQL_SAFE_UPDATES = 0;       

UPDATE coviddeaths_      SET continent = NULL WHERE continent = '';
UPDATE covidvaccinations SET continent = NULL WHERE continent = '';

SET SQL_SAFE_UPDATES = 1;


SELECT
    SUM(continent IS NOT NULL) AS country_rows,
    SUM(continent IS NULL)     AS grouped_rows
FROM coviddeaths_;



/* ---------------------------------------------------------------------
   SELECTING THE DATA 
   --------------------------------------------------------------------- */

SELECT location, date, total_cases, new_cases, total_deaths, population
FROM coviddeaths_
WHERE continent IS NOT NULL
ORDER BY 1, 2;                  -- 1 = location, 2 = date


/* ---------------------------------------------------------------------
   TOTAL CASES vs TOTAL DEATHS
   --------------------------------------------------------------------- */

SELECT location, date, total_cases, total_deaths,
       (total_deaths / total_cases) * 100 AS death_percentage
FROM coviddeaths_
WHERE location LIKE '%India%'
  AND continent IS NOT NULL
ORDER BY 1, 2;


/* ---------------------------------------------------------------------
   TOTAL CASES vs POPULATION
   --------------------------------------------------------------------- */

SELECT location, date, population, total_cases,
       (total_cases / population) * 100 AS percent_population_infected
FROM coviddeaths_
WHERE location LIKE '%India%'
  AND continent IS NOT NULL
ORDER BY 1, 2;


/* ---------------------------------------------------------------------
   COUNTRIES WITH THE HIGHEST INFECTION RATE vs POPULATION
   --------------------------------------------------------------------- */

SELECT location, population,
       MAX(total_cases)                       AS highest_infection_count,
       MAX(total_cases / population) * 100    AS percent_population_infected
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY location, population
ORDER BY percent_population_infected DESC;


/* ---------------------------------------------------------------------
   COUNTRIES WITH THE HIGHEST DEATH COUNT
   --------------------------------------------------------------------- */

SELECT location,
       MAX(CAST(total_deaths AS SIGNED)) AS total_death_count
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY location
ORDER BY total_death_count DESC;


/* ---------------------------------------------------------------------
   BREAKING THINGS DOWN BY CONTINENT
   --------------------------------------------------------------------- */

SELECT continent,
       MAX(CAST(total_deaths AS SIGNED)) AS total_death_count
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY continent
ORDER BY total_death_count DESC;



/* ---------------------------------------------------------------------
   GLOBAL NUMBERS
   --------------------------------------------------------------------- */

SELECT date,
       SUM(new_cases)                                           AS total_cases,
       SUM(CAST(new_deaths AS SIGNED))                          AS total_deaths,
       SUM(CAST(new_deaths AS SIGNED)) / SUM(new_cases) * 100   AS death_percentage
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY date
ORDER BY 1, 2;



/* ---------------------------------------------------------------------
   JOINING THE TWO TABLES
   --------------------------------------------------------------------- */

SELECT dea.continent, dea.location, dea.date, dea.population,
       vac.new_vaccinations
FROM coviddeaths_ dea
JOIN covidvaccinations vac
  ON dea.location = vac.location
 AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL
ORDER BY 2, 3;


/* ---------------------------------------------------------------------
   ROLLING TOTAL OF VACCINATIONS (USING WINDOW FUNCTION)
   --------------------------------------------------------------------- */

SELECT dea.continent, dea.location, dea.date, dea.population,
       vac.new_vaccinations,
       SUM(CAST(vac.new_vaccinations AS SIGNED))
           OVER (PARTITION BY dea.location ORDER BY dea.date)  AS rolling_people_vaccinated
FROM coviddeaths_ dea
JOIN covidvaccinations vac
  ON dea.location = vac.location
 AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL
ORDER BY 2, 3;


/* ---------------------------------------------------------------------
   USING A CTE TO CALCULATE
   --------------------------------------------------------------------- */

WITH pop_vs_vac (continent, location, date, population,
                 new_vaccinations, rolling_people_vaccinated) AS
(
    SELECT dea.continent, dea.location, dea.date, dea.population,
           vac.new_vaccinations,
           SUM(CAST(vac.new_vaccinations AS SIGNED))
               OVER (PARTITION BY dea.location ORDER BY dea.date)
    FROM coviddeaths_ dea
    JOIN covidvaccinations vac
      ON dea.location = vac.location
     AND dea.date     = vac.date
    WHERE dea.continent IS NOT NULL
)
SELECT *,
       (rolling_people_vaccinated / population) * 100 AS percent_vaccinated
FROM pop_vs_vac;


/* ---------------------------------------------------------------------
   SAME THING WITH A TEMPORARY TABLE
   --------------------------------------------------------------------- */

DROP TEMPORARY TABLE IF EXISTS percent_population_vaccinated;

CREATE TEMPORARY TABLE percent_population_vaccinated
(
    continent                  VARCHAR(255),
    location                   VARCHAR(255),
    date                       DATE,
    population                 BIGINT,
    new_vaccinations           BIGINT,
    rolling_people_vaccinated  BIGINT
);

INSERT INTO percent_population_vaccinated
SELECT dea.continent, dea.location, dea.date, dea.population,
       CAST(vac.new_vaccinations AS SIGNED),
       SUM(CAST(vac.new_vaccinations AS SIGNED))
           OVER (PARTITION BY dea.location ORDER BY dea.date)
FROM coviddeaths_ dea
JOIN covidvaccinations vac
  ON dea.location = vac.location
 AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL;

SELECT *,
       (rolling_people_vaccinated / population) * 100 AS percent_vaccinated
FROM percent_population_vaccinated;


/* ---------------------------------------------------------------------
   CREATING A VIEW FOR VISUALIZATION IN TABLEAU
   --------------------------------------------------------------------- */

CREATE OR REPLACE VIEW percent_population_vaccinated_view AS
SELECT dea.continent, dea.location, dea.date, dea.population,
       vac.new_vaccinations,
       SUM(CAST(vac.new_vaccinations AS SIGNED))
           OVER (PARTITION BY dea.location ORDER BY dea.date) AS rolling_people_vaccinated
FROM coviddeaths_ dea
JOIN covidvaccinations vac
  ON dea.location = vac.location
 AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL;

SELECT * FROM percent_population_vaccinated_view LIMIT 100;


/* ---------------------------------------------------------------------
   The queries which will be used for the Tableau dashboard
   --------------------------------------------------------------------- */

-- 1) Global numbers
SELECT SUM(new_cases) AS total_cases,
       SUM(CAST(new_deaths AS SIGNED)) AS total_deaths,
       SUM(CAST(new_deaths AS SIGNED)) / SUM(new_cases) * 100 AS death_percentage
FROM coviddeaths_
WHERE continent IS NOT NULL;

-- 2) Total deaths per continent (excluding aggregates)
SELECT location, SUM(CAST(new_deaths AS SIGNED)) AS total_death_count
FROM coviddeaths_
WHERE continent IS NULL
  AND location NOT IN ('World', 'European Union', 'International',
                       'High income', 'Upper middle income',
                       'Lower middle income', 'Low income')
GROUP BY location
ORDER BY total_death_count DESC;

-- 3) Highest infection rate per country
SELECT location, population,
       MAX(total_cases) AS highest_infection_count,
       MAX(total_cases / population) * 100 AS percent_population_infected
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY location, population
ORDER BY percent_population_infected DESC;

-- 4) Same, split by date (for a forecast / trend line)
SELECT location, population, date,
       MAX(total_cases) AS highest_infection_count,
       MAX(total_cases / population) * 100 AS percent_population_infected
FROM coviddeaths_
WHERE continent IS NOT NULL
GROUP BY location, population, date
ORDER BY percent_population_infected DESC;







