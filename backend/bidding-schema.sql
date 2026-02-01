-- Service bidding system for reverse Uber concept
CREATE TABLE service_bids (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID REFERENCES service_requests(id) ON DELETE CASCADE,
    provider_id UUID REFERENCES users(id) ON DELETE CASCADE,
    estimated_price DECIMAL(10, 2) NOT NULL,
    estimated_arrival_time INTEGER, -- minutes
    message TEXT, -- provider's message to driver
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'withdrawn')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    accepted_at TIMESTAMP,
    
    -- Prevent duplicate bids from same provider
    UNIQUE(request_id, provider_id)
);

-- Indexes for performance
CREATE INDEX idx_bids_request ON service_bids(request_id);
CREATE INDEX idx_bids_provider ON service_bids(provider_id);
CREATE INDEX idx_bids_status ON service_bids(status);

-- Provider response time tracking
CREATE TABLE provider_response_metrics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    provider_id UUID REFERENCES users(id) ON DELETE CASCADE,
    request_id UUID REFERENCES service_requests(id) ON DELETE CASCADE,
    response_time_seconds INTEGER, -- how fast they responded to request
    acceptance_rate DECIMAL(3, 2), -- rolling acceptance rate
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Real-time provider locations for better matching
CREATE TABLE provider_locations (
    provider_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    latitude DECIMAL(10, 8) NOT NULL,
    longitude DECIMAL(11, 8) NOT NULL,
    heading DECIMAL(5, 2), -- direction they're facing
    speed DECIMAL(5, 2), -- current speed
    is_online BOOLEAN DEFAULT TRUE,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Driver preferences for provider selection
CREATE TABLE driver_preferences (
    driver_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    preferred_price_range VARCHAR(20) DEFAULT 'medium', -- low, medium, high
    preferred_response_time INTEGER DEFAULT 15, -- max minutes
    auto_accept_threshold DECIMAL(10, 2), -- auto-accept if price below this
    preferred_provider_types TEXT[], -- array of service types
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);



CREATE TABLE IF NOT EXISTS bids (
    id SERIAL PRIMARY KEY,
    request_id UUID REFERENCES service_requests(id),
    provider_id UUID REFERENCES users(id),
    estimated_price DECIMAL(10,2),
    estimated_arrival_time INTEGER,
    message TEXT,
    status VARCHAR(20) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT NOW()
);
