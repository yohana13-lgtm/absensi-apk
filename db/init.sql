-- ============================================================
-- Absensi System — Database Schema
-- PostgreSQL + pgvector
-- ============================================================

-- Enable pgvector extension for embedding storage
CREATE EXTENSION IF NOT EXISTS vector;

-- ─── Office Locations ────────────────────────────────────────
CREATE TABLE locations (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL,
    latitude    DOUBLE PRECISION NOT NULL,
    longitude   DOUBLE PRECISION NOT NULL,
    radius_m    INTEGER NOT NULL DEFAULT 100,
    is_active   BOOLEAN DEFAULT true,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- Default office location (Jakarta — update with actual coords)
INSERT INTO locations (name, latitude, longitude, radius_m)
VALUES ('Kantor Utama', -6.200000, 106.816666, 100);

-- ─── Users ───────────────────────────────────────────────────
CREATE TABLE users (
    id          SERIAL PRIMARY KEY,
    employee_id VARCHAR(50) UNIQUE NOT NULL,
    name        VARCHAR(100) NOT NULL,
    email       VARCHAR(150) UNIQUE NOT NULL,
    password    VARCHAR(255) NOT NULL,
    is_enrolled BOOLEAN DEFAULT false,
    created_at  TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW()
);

-- ─── Face Embeddings (3–5 per user) ─────────────────────────
CREATE TABLE face_embeddings (
    id          SERIAL PRIMARY KEY,
    user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    embedding   vector(512) NOT NULL,
    quality     FLOAT,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_face_embeddings_user ON face_embeddings(user_id);

-- ─── Attendance Logs ─────────────────────────────────────────
CREATE TABLE attendance (
    id                      SERIAL PRIMARY KEY,
    user_id                 INTEGER NOT NULL REFERENCES users(id),
    photo_url               TEXT,

    -- Face recognition
    similarity_score        FLOAT,
    matched_embedding_id    INTEGER REFERENCES face_embeddings(id),

    -- Liveness
    liveness_passed         BOOLEAN NOT NULL DEFAULT false,
    liveness_details        JSONB,

    -- Location
    latitude                DOUBLE PRECISION,
    longitude               DOUBLE PRECISION,
    gps_valid               BOOLEAN,
    distance_meters         FLOAT,
    location_id             INTEGER REFERENCES locations(id),

    -- IP
    ip_address              INET,
    ip_location             JSONB,
    ip_gps_mismatch         BOOLEAN DEFAULT false,

    -- Result
    status                  VARCHAR(20) NOT NULL DEFAULT 'pending'
                            CHECK (status IN ('valid', 'rejected', 'suspicious', 'pending')),
    rejection_reason        TEXT,

    -- Metadata
    device_info             JSONB,
    created_at              TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_attendance_user      ON attendance(user_id);
CREATE INDEX idx_attendance_status    ON attendance(status);
CREATE INDEX idx_attendance_created   ON attendance(created_at);

-- ─── Suspicious Activity Log ─────────────────────────────────
CREATE TABLE suspicious_logs (
    id              SERIAL PRIMARY KEY,
    user_id         INTEGER REFERENCES users(id),
    attendance_id   INTEGER REFERENCES attendance(id),
    reason          TEXT NOT NULL,
    severity        VARCHAR(10) DEFAULT 'medium'
                    CHECK (severity IN ('low', 'medium', 'high')),
    metadata        JSONB,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_suspicious_user ON suspicious_logs(user_id);
