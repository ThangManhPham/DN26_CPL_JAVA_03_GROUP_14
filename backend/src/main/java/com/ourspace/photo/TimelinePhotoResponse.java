package com.ourspace.photo;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record TimelinePhotoResponse(UUID id, UUID coupleId, UUID senderId, String senderDisplayName,
                                    String mimeType, long sizeBytes, Instant createdAt, String imagePath,
                                    String note, List<ReactionResponse> reactions) {}
