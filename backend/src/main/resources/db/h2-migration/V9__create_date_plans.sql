CREATE TABLE date_plans (
    id UUID PRIMARY KEY,
    couple_id UUID NOT NULL REFERENCES couples(id),
    created_by UUID NOT NULL REFERENCES users(id),
    title VARCHAR(120) NOT NULL,
    city VARCHAR(80) NOT NULL,
    budget_amount INTEGER NOT NULL,
    currency VARCHAR(3) NOT NULL,
    duration_minutes INTEGER NOT NULL,
    interests VARCHAR(500) NOT NULL,
    notes VARCHAR(2000),
    suggestion VARCHAR(2000),
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT chk_date_plans_budget CHECK (budget_amount >= 0 AND budget_amount <= 100000000),
    CONSTRAINT chk_date_plans_duration CHECK (duration_minutes >= 30 AND duration_minutes <= 1440),
    CONSTRAINT chk_date_plans_status CHECK (status IN ('MANUAL', 'DRAFT'))
);
CREATE INDEX idx_date_plans_couple_updated ON date_plans(couple_id, updated_at DESC);
