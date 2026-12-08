CREATE TABLE sealed_messages (
    id UUID PRIMARY KEY,
    couple_id UUID NOT NULL REFERENCES couples(id),
    author_id UUID NOT NULL REFERENCES users(id),
    body VARCHAR(500) NOT NULL,
    open_on DATE NOT NULL,
    photo_id UUID REFERENCES photos(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_sealed_messages_couple_open ON sealed_messages(couple_id, open_on);
