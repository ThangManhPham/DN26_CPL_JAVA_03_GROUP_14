package com.ourspace.capsule;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "sealed_messages")
public class SealedMessage {
    @Id private UUID id;
    @Column(name = "couple_id", nullable = false) private UUID coupleId;
    @Column(name = "author_id", nullable = false) private UUID authorId;
    @Column(nullable = false, length = 500) private String body;
    @Column(name = "open_on", nullable = false) private LocalDate openOn;
    @Column(name = "photo_id") private UUID photoId;
    @Column(name = "created_at", nullable = false) private Instant createdAt;

    protected SealedMessage() {}

    public SealedMessage(UUID id, UUID coupleId, UUID authorId, String body, LocalDate openOn, UUID photoId) {
        this.id = id;
        this.coupleId = coupleId;
        this.authorId = authorId;
        this.body = body;
        this.openOn = openOn;
        this.photoId = photoId;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getCoupleId() { return coupleId; }
    public UUID getAuthorId() { return authorId; }
    public String getBody() { return body; }
    public LocalDate getOpenOn() { return openOn; }
    public UUID getPhotoId() { return photoId; }
    public Instant getCreatedAt() { return createdAt; }
}
