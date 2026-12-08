CREATE TABLE albums (
    id UUID PRIMARY KEY,
    couple_id UUID NOT NULL REFERENCES couples(id),
    title VARCHAR(80) NOT NULL,
    created_by UUID NOT NULL REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_albums_couple_created ON albums(couple_id, created_at DESC);

CREATE TABLE album_photos (
    album_id UUID NOT NULL REFERENCES albums(id),
    photo_id UUID NOT NULL REFERENCES photos(id),
    added_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (album_id, photo_id)
);
