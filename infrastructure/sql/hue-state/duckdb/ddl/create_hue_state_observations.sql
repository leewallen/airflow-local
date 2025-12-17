-- DuckDB DDL for Philips Hue Light State Observations
-- API: Philips Hue Bridge API via local proxy
-- Tracks light state changes over time for monitoring and analytics

-- Create sequence for auto-incrementing observation_id
CREATE SEQUENCE IF NOT EXISTS hue_state_observation_id_seq;

DROP TABLE IF EXISTS hue_state_observations;

CREATE TABLE hue_state_observations (
  -- Primary Key and Timestamps
  observation_id BIGINT PRIMARY KEY DEFAULT nextval('hue_state_observation_id_seq'),
  observation_time TIMESTAMP NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

  -- Light Identification
  light_id VARCHAR NOT NULL,           -- Philips Hue light ID (e.g., "1", "2")
  light_name VARCHAR,                  -- Human-readable light name (e.g., "Living Room Lamp")
  light_type VARCHAR,                  -- Light type (e.g., "Extended color light", "Dimmable light")
  model_id VARCHAR,                    -- Manufacturer model ID
  manufacturer_name VARCHAR,           -- Manufacturer (e.g., "Philips")
  product_name VARCHAR,                -- Product name (e.g., "Hue color lamp")

  -- Light State
  "on" BOOLEAN,                        -- Whether light is on (true) or off (false)
  brightness INTEGER,                  -- Brightness value (0-254, where 1 is minimum and 254 is maximum)
  hue INTEGER,                         -- Hue value (0-65535, represents color on wheel)
  saturation INTEGER,                  -- Saturation value (0-254, where 0 is white and 254 is fully colored)
  color_temp INTEGER,                  -- Color temperature in mireds (153-500, warm to cool)
  color_mode VARCHAR,                  -- Current color mode ("hs" for hue/sat, "ct" for color temp, "xy" for CIE color space)

  -- CIE Color Space
  xy_x DOUBLE,                         -- X coordinate in CIE color space (0-1)
  xy_y DOUBLE,                         -- Y coordinate in CIE color space (0-1)

  -- State Metadata
  alert VARCHAR,                       -- Alert effect ("none", "select", "lselect")
  effect VARCHAR,                      -- Dynamic effect ("none", "colorloop")
  transition_time INTEGER,             -- Transition time in deciseconds (e.g., 4 = 400ms)
  reachable BOOLEAN,                   -- Whether light is reachable by the bridge

  -- Capability Information
  supports_color BOOLEAN,              -- Whether light supports color
  supports_color_temp BOOLEAN,         -- Whether light supports color temperature
  min_color_temp INTEGER,              -- Minimum color temperature (mireds)
  max_color_temp INTEGER,              -- Maximum color temperature (mireds)

  -- Group/Scene Context (optional)
  group_id VARCHAR,                    -- Group ID if light is part of a group
  group_name VARCHAR,                  -- Group name if applicable
  active_scene_id VARCHAR,             -- Active scene ID if in a scene
  active_scene_name VARCHAR            -- Active scene name if applicable
);

-- Create indexes for common query patterns
CREATE INDEX idx_hue_state_obs_time ON hue_state_observations(observation_time DESC);
CREATE INDEX idx_hue_state_obs_light ON hue_state_observations(light_id, observation_time DESC);
CREATE INDEX idx_hue_state_obs_created ON hue_state_observations(created_at DESC);
CREATE INDEX idx_hue_state_obs_reachable ON hue_state_observations(reachable, observation_time DESC);
CREATE INDEX idx_hue_state_obs_on_state ON hue_state_observations("on", observation_time DESC);
