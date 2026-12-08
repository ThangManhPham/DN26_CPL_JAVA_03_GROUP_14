CREATE TABLE photo_reactions (
    photo_id UUID NOT NULL REFERENCES photos(id),
    user_id UUID NOT NULL REFERENCES users(id),
    reaction_type VARCHAR(10) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (photo_id, user_id),
    CONSTRAINT chk_photo_reactions_type CHECK (reaction_type IN ('LOVE', 'LIKE', 'LAUGH', 'SAD'))
);
CREATE INDEX idx_photo_reactions_photo ON photo_reactions(photo_id);
