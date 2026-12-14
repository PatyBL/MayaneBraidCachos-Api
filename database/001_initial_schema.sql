
-- ==========================================
-- MAYANE BRAID CACHOS
-- Estrutura inicial do banco de dados
-- ==========================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ==========================================
-- 1. TIPOS DE CABELO
-- ==========================================

CREATE TABLE hair_types (
    code VARCHAR(2) PRIMARY KEY,
    category VARCHAR(20) NOT NULL,
    description TEXT
);

INSERT INTO hair_types (code, category) VALUES
('1A', 'Liso'),
('1B', 'Liso'),
('1C', 'Liso'),
('2A', 'Ondulado'),
('2B', 'Ondulado'),
('2C', 'Ondulado'),
('3A', 'Cacheado'),
('3B', 'Cacheado'),
('3C', 'Cacheado'),
('4A', 'Crespo'),
('4B', 'Crespo'),
('4C', 'Crespo');

-- ==========================================
-- 2. CLIENTES
-- ==========================================

CREATE TABLE customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name VARCHAR(120) NOT NULL,

    hair_type VARCHAR(2)
        REFERENCES hair_types(code),

    access_token_hash TEXT UNIQUE,

    created_at TIMESTAMPTZ
        DEFAULT NOW()
);

-- ==========================================
-- 3. PROCEDIMENTOS
-- ==========================================

CREATE TABLE services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name VARCHAR(120) NOT NULL,

    description TEXT,

    base_price NUMERIC(10,2) NOT NULL DEFAULT 0,

    duration_minutes INTEGER NOT NULL,

    buffer_minutes INTEGER NOT NULL DEFAULT 0,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ DEFAULT NOW(),

    CHECK (base_price >= 0),
    CHECK (duration_minutes > 0),
    CHECK (buffer_minutes >= 0)
);

-- ==========================================
-- 4. PREÇOS POR TIPO DE CABELO
-- ==========================================

CREATE TABLE service_hair_prices (
    service_id UUID REFERENCES services(id)
        ON DELETE CASCADE,

    hair_type VARCHAR(2) REFERENCES hair_types(code),

    base_price NUMERIC(10,2) NOT NULL,

    PRIMARY KEY (service_id, hair_type),

    CHECK (base_price >= 0)
);

-- ==========================================
-- 5. CONFIGURAÇÕES DO SALÃO
-- ==========================================

CREATE TABLE business_settings (
    id BOOLEAN PRIMARY KEY DEFAULT TRUE,

    cancellation_deadline_days INTEGER
        NOT NULL DEFAULT 5,

    daily_capacity INTEGER
        NOT NULL DEFAULT 5,

    slot_interval_minutes INTEGER
        NOT NULL DEFAULT 30,

    timezone VARCHAR(60)
        NOT NULL DEFAULT 'America/Bahia',

    CHECK (id = TRUE),
    CHECK (cancellation_deadline_days >= 0),
    CHECK (daily_capacity > 0),
    CHECK (slot_interval_minutes > 0)
);

INSERT INTO business_settings (id)
VALUES (TRUE);

-- ==========================================
-- 6. HORÁRIOS DE FUNCIONAMENTO
-- ==========================================

CREATE TABLE business_hours (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    weekday INTEGER NOT NULL,

    opening_time TIME NOT NULL,

    closing_time TIME NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    UNIQUE (weekday),

    CHECK (weekday BETWEEN 0 AND 6),
    CHECK (closing_time > opening_time)
);

-- ==========================================
-- 7. DATAS BLOQUEADAS
-- ==========================================

CREATE TABLE blocked_dates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    blocked_date DATE NOT NULL UNIQUE,

    reason TEXT,

    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==========================================
-- 8. AGENDAMENTOS
-- ==========================================

CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    customer_id UUID NOT NULL
        REFERENCES customers(id),

    start_at TIMESTAMPTZ NOT NULL,

    end_at TIMESTAMPTZ NOT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'pending',

    estimated_total NUMERIC(10,2),

    final_total NUMERIC(10,2),

    hair_photo_path TEXT,

    client_message TEXT,

    created_at TIMESTAMPTZ DEFAULT NOW(),

    confirmed_at TIMESTAMPTZ,

    CHECK (end_at > start_at),

    CHECK (
        status IN (
            'pending',
            'confirmed',
            'rejected',
            'cancelled',
            'completed'
        )
    ),

    CHECK (estimated_total IS NULL OR estimated_total >= 0),

    CHECK (final_total IS NULL OR final_total >= 0)
);

-- Impede dois agendamentos ativos
-- de ocuparem o mesmo intervalo.

ALTER TABLE appointments
ADD CONSTRAINT appointments_no_time_overlap
EXCLUDE USING gist (
    tstzrange(start_at, end_at, '[)') WITH &&
)
WHERE (
    status IN ('pending', 'confirmed')
);

-- ==========================================
-- 9. PROCEDIMENTOS DO AGENDAMENTO
-- ==========================================

CREATE TABLE appointment_services (
    appointment_id UUID
        REFERENCES appointments(id)
        ON DELETE CASCADE,

    service_id UUID
        REFERENCES services(id),

    service_name_snapshot VARCHAR(120) NOT NULL,

    estimated_price_snapshot NUMERIC(10,2) NOT NULL,

    duration_snapshot INTEGER NOT NULL,

    PRIMARY KEY (appointment_id, service_id),

    CHECK (estimated_price_snapshot >= 0),

    CHECK (duration_snapshot > 0)
);

-- ==========================================
-- 10. SOLICITAÇÕES DE ALTERAÇÃO
-- ==========================================

CREATE TABLE appointment_change_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    appointment_id UUID NOT NULL
        REFERENCES appointments(id),

    request_type VARCHAR(20) NOT NULL,

    proposed_start_at TIMESTAMPTZ,

    status VARCHAR(20) NOT NULL DEFAULT 'pending',

    requested_at TIMESTAMPTZ DEFAULT NOW(),

    resolved_at TIMESTAMPTZ,

    CHECK (
        request_type IN ('reschedule', 'cancel')
    ),

    CHECK (
        status IN ('pending', 'approved', 'rejected')
    )
);

-- ==========================================
-- 11. ÍNDICES
-- ==========================================

CREATE INDEX idx_appointments_customer
ON appointments(customer_id);

CREATE INDEX idx_appointments_start
ON appointments(start_at);

CREATE INDEX idx_appointments_status
ON appointments(status);

CREATE INDEX idx_change_requests_appointment
ON appointment_change_requests(appointment_id);

-- ==========================================
-- 12. PROTEÇÃO DAS TABELAS
-- ==========================================

ALTER TABLE hair_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE services ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_hair_prices ENABLE ROW LEVEL SECURITY;
ALTER TABLE business_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE business_hours ENABLE ROW LEVEL SECURITY;
ALTER TABLE blocked_dates ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointment_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointment_change_requests ENABLE ROW LEVEL SECURITY;
