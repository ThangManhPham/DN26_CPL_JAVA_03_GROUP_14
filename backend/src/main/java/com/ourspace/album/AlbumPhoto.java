package com.ourspace.album;

import jakarta.persistence.Column;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "album_photos")
public class AlbumPhoto {
    @EmbeddedId private AlbumPhotoId id;
    @Column(name = "added_at", nullable = false) private Instant addedAt;

    protected AlbumPhoto() {}

    public AlbumPhoto(UUID albumId, UUID photoId) {
        this.id = new AlbumPhotoId(albumId, photoId);
        this.addedAt = Instant.now();
    }

    public UUID getAlbumId() { return id.getAlbumId(); }
    public UUID getPhotoId() { return id.getPhotoId(); }
    public Instant getAddedAt() { return addedAt; }
}
