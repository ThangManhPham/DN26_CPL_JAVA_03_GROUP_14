package com.ourspace.photo;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import java.io.Serializable;
import java.util.UUID;

@Embeddable
public class PhotoReactionId implements Serializable {
    @Column(name = "photo_id", nullable = false) private UUID photoId;
    @Column(name = "user_id", nullable = false) private UUID userId;

    protected PhotoReactionId() {}

    public PhotoReactionId(UUID photoId, UUID userId) {
        this.photoId = photoId;
        this.userId = userId;
    }

    public UUID getPhotoId() { return photoId; }
    public UUID getUserId() { return userId; }

    @Override
    public boolean equals(Object other) {
        if (this == other) return true;
        if (!(other instanceof PhotoReactionId that)) return false;
        return photoId.equals(that.photoId) && userId.equals(that.userId);
    }

    @Override
    public int hashCode() {
        return photoId.hashCode() * 31 + userId.hashCode();
    }
}
