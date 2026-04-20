local addonName, ChatterNatter = ...

-- Constants for ChatterNatter
-- Centralized location for all magic numbers and configuration values

local Constants = {}
ChatterNatter.Constants = Constants

-- Frame level offsets (relative to chat frame base level)
Constants.FRAME_LEVEL = {
    INDICATOR = 10,      -- Scroll indicators
    BUTTON = 20,         -- Copy button, scroll-to-bottom button
    OVERLAY = 30,        -- Overlays and popups
    TAB_BAR = 5,         -- Custom tab bar
}

-- Timer delays (in seconds)
Constants.DELAY = {
    REFRESH_SHORT = 0.1,    -- Quick refresh after UI changes
    REFRESH_MEDIUM = 0.2,   -- Medium delay for frame updates
    REFRESH_LONG = 0.5,     -- Longer delay for initialization
    INIT_DELAY = 1.5,       -- Initial load delay
    STATIC_POPUP = 0.01,    -- StaticPopup editBox access delay
}

-- Message storage configuration
Constants.MESSAGE_STORAGE = {
    CONVERSION_THRESHOLD = 5000,  -- Messages before converting to historical
    BATCH_LIMIT = 10,             -- Number of historical batches to keep
    PRUNE_AGE_HOURS = 1,          -- Age in hours before pruning current messages
    PRUNE_COUNT_LIMIT = 1000,     -- Maximum messages in current storage
}

-- Performance thresholds
Constants.PERFORMANCE = {
    BATCH_SIZE = 10,              -- Items to process per batch
    ONUPDATE_THROTTLE_MS = 16,    -- ~60fps throttling
    REFRESH_DEBOUNCE_MS = 200,    -- Debounce delay for refresh calls
}

-- UI configuration
Constants.UI = {
    BUTTON_FADE_ALPHA = 0.3,      -- Faded button alpha
    BUTTON_SHOW_ALPHA = 1.0,      -- Full button alpha
    BUTTON_AUTO_HIDE_SECONDS = 2, -- Auto-hide delay for buttons
}

-- Alt name scanning
Constants.ALT_NAMES = {
    SCAN_THROTTLE_SECONDS = 10,   -- Minimum seconds between scans
}

-- Chat frame iteration
Constants.CHAT_FRAMES = {
    MAX_WINDOWS = NUM_CHAT_WINDOWS or 10, -- Maximum chat windows
}

return Constants
