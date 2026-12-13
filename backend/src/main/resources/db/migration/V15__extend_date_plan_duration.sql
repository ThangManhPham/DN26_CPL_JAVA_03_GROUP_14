ALTER TABLE date_plans DROP CONSTRAINT chk_date_plans_duration;
ALTER TABLE date_plans ADD CONSTRAINT chk_date_plans_duration
    CHECK (duration_minutes >= 30 AND duration_minutes <= 10080);