-- DuckDB DDL for OpenWeatherMap Weather Observations
-- Location: 47.7972° N, 122.2029° W
-- API: https://api.openweathermap.org/data/2.5/weather

-- Create sequence for auto-incrementing observation_id
CREATE SEQUENCE IF NOT EXISTS observation_id_seq;

DROP TABLE IF EXISTS weather_observations;

CREATE TABLE weather_observations (
  -- Primary Key and Timestamps
  observation_id BIGINT PRIMARY KEY DEFAULT nextval('observation_id_seq'),
  observation_time TIMESTAMP NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

  -- Location Information
  latitude DOUBLE NOT NULL,
  longitude DOUBLE NOT NULL,
  city_id INTEGER,
  city_name VARCHAR,
  country_code VARCHAR(2),
  timezone_offset INTEGER,

  -- Weather Conditions (from weather array - storing first element)
  weather_id INTEGER,
  weather_main VARCHAR,           -- e.g., "Clear", "Clouds", "Rain"
  weather_description VARCHAR,    -- e.g., "clear sky", "scattered clouds"
  weather_icon VARCHAR,           -- Icon code for UI rendering

  -- Temperature and Pressure Data
  temp DOUBLE,                    -- Temperature in Kelvin
  feels_like DOUBLE,              -- Feels-like temperature
  temp_min DOUBLE,                -- Minimum temperature
  temp_max DOUBLE,                -- Maximum temperature
  pressure INTEGER,               -- Pressure in hPa
  humidity INTEGER,               -- Humidity percentage (0-100)
  sea_level INTEGER,              -- Atmospheric pressure at sea level
  grnd_level INTEGER,             -- Atmospheric pressure at ground level

  -- Wind Information
  wind_speed DOUBLE,              -- Wind speed in m/s
  wind_deg INTEGER,               -- Wind direction in degrees (0-359)
  wind_gust DOUBLE,               -- Wind gust speed in m/s (optional)

  -- Precipitation and Clouds
  visibility INTEGER,             -- Visibility in meters
  cloudiness INTEGER,             -- Cloud coverage percentage (0-100)
  rain_1h DOUBLE,                 -- Precipitation in last 1 hour (mm, optional)
  snow_1h DOUBLE,                 -- Snow in last 1 hour (mm, optional)

  -- Sunrise and Sunset
  sunrise TIMESTAMP,              -- Sunrise time
  sunset TIMESTAMP                -- Sunset time
);

-- Create indexes for common query patterns
CREATE INDEX idx_weather_observations_time ON weather_observations(observation_time DESC);
CREATE INDEX idx_weather_observations_location ON weather_observations(latitude, longitude);
CREATE INDEX idx_weather_observations_created ON weather_observations(created_at DESC);

-- Add comments to document the table purpose
COMMENT ON TABLE weather_observations IS 'Weather observations from OpenWeatherMap API. Stores point-in-time weather data including temperature, wind, precipitation, and cloud coverage.';
COMMENT ON COLUMN weather_observations.observation_time IS 'Time of the weather observation from API (unix timestamp converted to TIMESTAMP)';
COMMENT ON COLUMN weather_observations.weather_main IS 'Main weather condition (Clear, Clouds, Rain, Drizzle, Thunderstorm, Snow, Mist, Smoke, Haze, Dust, Fog, Sand, Ash, Squall, Tornado)';
COMMENT ON COLUMN weather_observations.temp IS 'Temperature in Kelvin. Convert to Celsius with (K - 273.15) or Fahrenheit with ((K - 273.15) * 9/5 + 32)';
