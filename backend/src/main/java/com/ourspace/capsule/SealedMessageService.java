package com.ourspace.capsule;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.ourspace.common.exception.ApiException;
import com.ourspace.identity.repository.UserRepository;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import com.ourspace.photo.PhotoRepository;
import com.ourspace.photo.TimelineService;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SealedMessageService {
    private final SealedMessageRepository messages;
    private final PhotoRepository photos;
    private final UserRepository users;
    private final ActiveCoupleAccess couples;

    public SealedMessageService(SealedMessageRepository messages, PhotoRepository photos, UserRepository users,
                                 ActiveCoupleAccess couples) {
        this.messages = messages;
        this.photos = photos;
        this.users = users;
        this.couples = couples;
    }

    @Transactional
    public SealedMessageResponse create(UUID userId, String body, LocalDate openOn, UUID photoId, int offsetMinutes) {
        var couple = couples.require(userId);
        String text = body == null ? "" : body.trim();
        if (text.isEmpty() || text.length() > 500 || openOn == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_CAPSULE", "Write a message and choose an open date.");
        }
        LocalDate today = LocalDate.now(TimelineService.offset(offsetMinutes));
        if (!openOn.isAfter(today)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_CAPSULE", "Choose a date after today.");
        }
        if (photoId != null) {
            boolean sameCouple = photos.findById(photoId).filter(photo -> photo.getCoupleId().equals(couple.getId())).isPresent();
            if (!sameCouple) {
                throw new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found.");
            }
        }
        SealedMessage saved = messages.save(new SealedMessage(UUID.randomUUID(), couple.getId(), userId, text, openOn, photoId));
        return toResponse(saved, today, displayNames(List.of(saved)));
    }

    @Transactional(readOnly = true)
    public SealedMessagePage list(UUID userId, int offsetMinutes) {
        var couple = couples.require(userId);
        LocalDate today = LocalDate.now(TimelineService.offset(offsetMinutes));
        List<SealedMessage> found = messages.findByCoupleIdOrderByOpenOnAsc(couple.getId());
        Map<UUID, String> names = displayNames(found);
        return new SealedMessagePage(found.stream().map(message -> toResponse(message, today, names)).toList());
    }

    private Map<UUID, String> displayNames(List<SealedMessage> found) {
        return users.findAllById(found.stream().map(SealedMessage::getAuthorId).collect(Collectors.toSet())).stream()
                .collect(Collectors.toMap(user -> user.getId(), user -> user.getDisplayName()));
    }

    private static SealedMessageResponse toResponse(SealedMessage message, LocalDate today, Map<UUID, String> names) {
        boolean sealed = message.getOpenOn().isAfter(today);
        return new SealedMessageResponse(
                message.getId(),
                message.getAuthorId(),
                names.getOrDefault(message.getAuthorId(), ""),
                message.getOpenOn(),
                sealed,
                sealed ? null : message.getBody(),
                sealed ? null : message.getPhotoId(),
                sealed || message.getPhotoId() == null ? null : "/api/v1/photos/" + message.getPhotoId() + "/image",
                message.getPhotoId() != null);
    }

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record SealedMessageResponse(UUID id, UUID authorId, String authorDisplayName, LocalDate openOn,
                                        boolean sealed, String body, UUID photoId, String imagePath, boolean hasPhoto) {}
    public record SealedMessagePage(List<SealedMessageResponse> items) {}
    public record SealedMessageRequest(String body, LocalDate openOn, UUID photoId, Integer offsetMinutes) {}
}
