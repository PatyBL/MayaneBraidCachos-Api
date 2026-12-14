BEGIN;

-- =====================================================
-- 1. TIPOS DE CABELO
-- =====================================================

CREATE TABLE hair_types (
    id SERIAL PRIMARY KEY,
    code VARCHAR(2) NOT NULL UNIQUE,
    description VARCHAR(100) NOT NULL
);

INSERT INTO hair_types (code, description) VALUES
('1A', 'Liso fino'),
('1B', 'Liso médio'),
('1C', 'Liso grosso'),
('2A', 'Ondulado leve'),
('2B', 'Ondulado definido'),
('2C', 'Ondulado intenso'),
('3A', 'Cacheado aberto'),
('3B', 'Cacheado definido'),
('3C', 'Cacheado fechado'),
('4A', 'Crespo com cachos definidos'),
('4B', 'Crespo em formato zigue-zague'),
('4C', 'Crespo com definição menos aparente');


-- =====================================================
-- 2. CLIENTES
-- =====================================================

CREATE TABLE customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name VARCHAR(120) NOT NULL,

    hair_type_id INTEGER NOT NULL
        REFERENCES hair_types(id),

    email VARCHAR(255) NOT NULL UNIQUE,

    email_verified BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- =====================================================
-- 3. SERVIÇOS
-- =====================================================

CREATE TABLE services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name VARCHAR(120) NOT NULL,

    description TEXT,

    base_price NUMERIC(10,2) NOT NULL DEFAULT 0,

    duration INTEGER NOT NULL,

    buffer_time INTEGER NOT NULL DEFAULT 0,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (base_price >= 0),

    CHECK (duration > 0),

    CHECK (buffer_time >= 0)
);


-- =====================================================
-- 4. PREÇOS POR TIPO DE CABELO
-- =====================================================

CREATE TABLE service_hair_prices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    service_id UUID NOT NULL
        REFERENCES services(id)
        ON DELETE CASCADE,

    hair_type_id INTEGER NOT NULL
        REFERENCES hair_types(id),

    base_price NUMERIC(10,2) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (service_id, hair_type_id),

    CHECK (base_price >= 0)
);


-- =====================================================
-- 5. CONFIGURAÇÕES DO SALÃO
-- =====================================================

CREATE TABLE business_settings (
    id INTEGER PRIMARY KEY DEFAULT 1,

    daily_capacity INTEGER NOT NULL DEFAULT 5,

    cancellation_deadline_hours INTEGER NOT NULL DEFAULT 24,

    rescheduling_deadline_hours INTEGER NOT NULL DEFAULT 24,

    appointment_interval_minutes INTEGER NOT NULL DEFAULT 30,

    timezone VARCHAR(50) NOT NULL DEFAULT 'America/Bahia',

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (id = 1),

    CHECK (daily_capacity > 0),

    CHECK (cancellation_deadline_hours >= 0),

    CHECK (rescheduling_deadline_hours >= 0),

    CHECK (appointment_interval_minutes > 0)
);

INSERT INTO business_settings (
    id,
    daily_capacity,
    cancellation_deadline_hours,
    rescheduling_deadline_hours,
    appointment_interval_minutes
)
VALUES (1, 5, 24, 24, 30);


-- =====================================================
-- 6. HORÁRIOS DE FUNCIONAMENTO
-- =====================================================

CREATE TABLE business_hours (
    id SERIAL PRIMARY KEY,

    day_of_week SMALLINT NOT NULL UNIQUE,

    opening_time TIME NOT NULL,

    closing_time TIME NOT NULL,

    active BOOLEAN NOT NULL DEFAULT TRUE,

    CHECK (day_of_week BETWEEN 0 AND 6),

    CHECK (opening_time < closing_time)
);

INSERT INTO business_hours (
    day_of_week,
    opening_time,
    closing_time,
    active
) VALUES
(0, '08:00', '17:00', FALSE),
(1, '08:00', '18:00', TRUE),
(2, '08:00', '18:00', TRUE),
(3, '08:00', '18:00', TRUE),
(4, '08:00', '18:00', TRUE),
(5, '08:00', '18:00', TRUE),
(6, '08:00', '17:00', TRUE);


-- =====================================================
-- 7. DATAS BLOQUEADAS
-- =====================================================

CREATE TABLE blocked_dates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    blocked_date DATE NOT NULL UNIQUE,

    reason VARCHAR(255),

    active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- =====================================================
-- 8. AGENDAMENTOS
-- =====================================================

CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    customer_id UUID NOT NULL
        REFERENCES customers(id),

    starts_at TIMESTAMPTZ NOT NULL,

    ends_at TIMESTAMPTZ NOT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'pending',

    estimated_total NUMERIC(10,2) NOT NULL DEFAULT 0,

    final_price NUMERIC(10,2),

    photo_path VARCHAR(500) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (ends_at > starts_at),

    CHECK (estimated_total >= 0),

    CHECK (final_price IS NULL OR final_price >= 0),

    CHECK (
        status IN (
            'pending',
            'confirmed',
            'rejected',
            'cancelled',
            'completed'
        )
    ),

    EXCLUDE USING gist (
        tstzrange(starts_at, ends_at, '[)') WITH &&
    )
    WHERE (status IN ('pending', 'confirmed'))
);


-- Impede que um cliente tenha mais de um
-- agendamento pendente ou confirmado.

CREATE UNIQUE INDEX unique_active_appointment_per_customer
ON appointments (customer_id)
WHERE status IN ('pending', 'confirmed');


-- =====================================================
-- 9. SERVIÇOS DE CADA AGENDAMENTO
-- =====================================================

CREATE TABLE appointment_services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    appointment_id UUID NOT NULL
        REFERENCES appointments(id)
        ON DELETE CASCADE,

    service_id UUID NOT NULL
        REFERENCES services(id),

    service_name VARCHAR(120) NOT NULL,

    unit_price NUMERIC(10,2) NOT NULL,

    duration_minutes INTEGER NOT NULL,

    buffer_minutes INTEGER NOT NULL DEFAULT 0,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (unit_price >= 0),

    CHECK (duration_minutes > 0),

    CHECK (buffer_minutes >= 0)
);


-- =====================================================
-- 10. SOLICITAÇÕES DE ALTERAÇÃO DE AGENDAMENTO
-- =====================================================

CREATE TABLE appointment_change_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    appointment_id UUID NOT NULL
        REFERENCES appointments(id),

    request_type VARCHAR(20) NOT NULL,

    requested_start_at TIMESTAMPTZ,

    requested_end_at TIMESTAMPTZ,

    status VARCHAR(20) NOT NULL DEFAULT 'pending',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    reviewed_at TIMESTAMPTZ,

    CHECK (
        request_type IN (
            'cancellation',
            'rescheduling'
        )
    ),

    CHECK (
        status IN (
            'pending',
            'approved',
            'rejected'
        )
    ),

    CHECK (
        (
            request_type = 'cancellation'
            AND requested_start_at IS NULL
            AND requested_end_at IS NULL
        )
        OR
        (
            request_type = 'rescheduling'
            AND requested_start_at IS NOT NULL
            AND requested_end_at IS NOT NULL
            AND requested_end_at > requested_start_at
        )
    )
);


-- Impede mais de uma solicitação pendente
-- para o mesmo agendamento.

CREATE UNIQUE INDEX unique_pending_change_request
ON appointment_change_requests (appointment_id)
WHERE status = 'pending';


-- =====================================================
-- 11. ÍNDICES PARA CONSULTAS
-- =====================================================

CREATE INDEX idx_appointments_customer
ON appointments (customer_id);

CREATE INDEX idx_appointments_starts_at
ON appointments (starts_at);

CREATE INDEX idx_appointments_status
ON appointments (status);

CREATE INDEX idx_appointment_services_appointment
ON appointment_services (appointment_id);

CREATE INDEX idx_change_requests_appointment
ON appointment_change_requests (appointment_id);


COMMIT;