-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Users table (both drivers and service providers)
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone VARCHAR(20) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    user_type VARCHAR(20) NOT NULL CHECK (user_type IN ('driver', 'provider', 'admin')),
    profile_photo VARCHAR(500),
    is_verified BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Driver profiles
CREATE TABLE driver_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    license_number VARCHAR(50),
    vehicle_make VARCHAR(100),
    vehicle_model VARCHAR(100),
    vehicle_year INTEGER,
    vehicle_plate VARCHAR(20),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Service provider profiles
CREATE TABLE provider_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    business_name VARCHAR(255),
    service_type VARCHAR(50) NOT NULL CHECK (service_type IN ('mechanic', 'fuel', 'towing', 'tire', 'carwash', 'battery')),
    license_number VARCHAR(100),
    rating DECIMAL(2,1) DEFAULT 0.0,
    total_jobs INTEGER DEFAULT 0,
    is_available BOOLEAN DEFAULT TRUE,
    current_latitude DECIMAL(10, 8),
    current_longitude DECIMAL(11, 8),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Service requests (like Uber trips)
CREATE TABLE service_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    driver_id UUID REFERENCES users(id),
    provider_id UUID REFERENCES users(id),
    service_type VARCHAR(50) NOT NULL,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'in_progress', 'awaiting_driver_confirmation', 'completed', 'cancelled')),
    pickup_latitude DECIMAL(10, 8) NOT NULL,
    pickup_longitude DECIMAL(11, 8) NOT NULL,
    pickup_address TEXT,
    description TEXT,
    photo_url VARCHAR(500),
    estimated_price DECIMAL(10, 2),
    final_price DECIMAL(10, 2),
    requested_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    accepted_at TIMESTAMP,
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    cancelled_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Ratings and reviews
CREATE TABLE reviews (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID REFERENCES service_requests(id),
    reviewer_id UUID REFERENCES users(id),
    reviewee_id UUID REFERENCES users(id),
    rating INTEGER CHECK (rating >= 1 AND rating <= 5),
    comment TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Payments
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID REFERENCES service_requests(id),
    amount DECIMAL(10, 2) NOT NULL,
    payment_method VARCHAR(50),
    transaction_id VARCHAR(255),
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'failed')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for performance
CREATE INDEX idx_users_phone ON users(phone);
CREATE INDEX idx_users_type ON users(user_type);
CREATE INDEX idx_requests_status ON service_requests(status);
CREATE INDEX idx_requests_driver ON service_requests(driver_id);
CREATE INDEX idx_requests_provider ON service_requests(provider_id);
CREATE INDEX idx_provider_location ON provider_profiles(current_latitude, current_longitude);



-- ALTER TABLE provider_profiles: Add the 'is_approved' column
-- This column is essential for the Admin Panel's provider verification process.
ALTER TABLE provider_profiles
ADD COLUMN is_approved BOOLEAN DEFAULT FALSE;



-- CREATE TABLE: Add the missing 'sos_alerts' table
CREATE TABLE sos_alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE NOT NULL, -- The user who triggered the SOS (Driver/Provider)
    request_id UUID REFERENCES service_requests(id) ON DELETE SET NULL, -- Related service request (can be NULL)
    latitude DECIMAL(10, 8) NOT NULL,
    longitude DECIMAL(11, 8) NOT NULL,
    -- Reason helps categorize the emergency
    reason VARCHAR(50) NOT NULL CHECK (reason IN ('medical', 'safety', 'dispute', 'accident', 'other')),
    -- Status allows admins to track the progress of the incident
    status VARCHAR(20) DEFAULT 'unresolved' CHECK (status IN ('unresolved', 'in_progress', 'resolved', 'false_alarm')),
    -- Tracks the specific Admin user who took ownership of resolving the alert
    resolved_by_admin_id UUID REFERENCES users(id) ON DELETE SET NULL, -- Admin who handled it (can be NULL)
    alerted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- CREATE INDEX for quick lookup of active/unresolved alerts
CREATE INDEX idx_sos_status ON sos_alerts(status);


ALTER TABLE reviews
ADD CONSTRAINT unique_review_per_request UNIQUE (request_id, reviewer_id);


ALTER TABLE service_requests
ADD COLUMN provider_completed BOOLEAN DEFAULT FALSE,
ADD COLUMN driver_completed BOOLEAN DEFAULT FALSE;


ALTER TABLE service_requests
ALTER COLUMN status TYPE VARCHAR(50);

ALTER TABLE service_requests ADD COLUMN completion_checklist JSONB;