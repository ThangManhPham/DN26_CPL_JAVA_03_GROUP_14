CREATE TABLE couple_messages (
    id UUID PRIMARY KEY,
    couple_id UUID NOT NULL REFERENCES couples(id),
    sender_id UUID NOT NULL REFERENCES users(id),
    body VARCHAR(1000) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_couple_messages_couple_created ON couple_messages(couple_id, created_at);
