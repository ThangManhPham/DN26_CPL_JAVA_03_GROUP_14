package com.ourspace.album;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import java.io.Serializable;
import java.util.UUID;

@Embeddable
public class AlbumPhotoId implements Serializable {
    @Column(name = "album_id", nullable = false) private UUID albumId;
    @Column(name = "photo_id", nullable = false) private UUID photoId;

    protected AlbumPhotoId() {}

    public AlbumPhotoId(UUID albumId, UUID photoId) {
        this.albumId = albumId;
        this.photoId = photoId;
    }

    public UUID getAlbumId() { return albumId; }
    public UUID getPhotoId() { return photoId; }

    @Override
    public boolean equals(Object other) {
        if (this == other) return true;
        if (!(other instanceof AlbumPhotoId that)) return false;
        return albumId.equals(that.albumId) && photoId.equals(that.photoId);
    }

    @Override
    public int hashCode() {
        return albumId.hashCode() * 31 + photoId.hashCode();
    }
}
