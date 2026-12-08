CREATE TABLE ai_memory_stories (
    id UUID PRIMARY KEY,
    couple_id UUID NOT NULL REFERENCES couples(id),
    album_id UUID NOT NULL REFERENCES albums(id),
    requested_by UUID NOT NULL REFERENCES users(id),
    story_text VARCHAR(4000) NOT NULL,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT chk_memory_stories_status CHECK (status IN ('DRAFT'))
);
CREATE INDEX idx_memory_stories_couple ON ai_memory_stories(couple_id, created_at DESC);
