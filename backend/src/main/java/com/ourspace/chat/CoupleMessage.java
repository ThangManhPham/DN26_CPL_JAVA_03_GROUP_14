package com.ourspace.chat;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "couple_messages")
public class CoupleMessage {
    @Id private UUID id;
    @Column(name = "couple_id", nullable = false) private UUID coupleId;
    @Column(name = "sender_id", nullable = false) private UUID senderId;
    @Column(nullable = false, length = 1000) private String body;
    @Column(name = "created_at", nullable = false) private Instant createdAt;

    protected CoupleMessage() {}

    public CoupleMessage(UUID id, UUID coupleId, UUID senderId, String body) {
        this.id = id;
        this.coupleId = coupleId;
        this.senderId = senderId;
        this.body = body;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getCoupleId() { return coupleId; }
    public UUID getSenderId() { return senderId; }
    public String getBody() { return body; }
    public Instant getCreatedAt() { return createdAt; }
}
