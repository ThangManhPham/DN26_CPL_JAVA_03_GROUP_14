package com.ourspace.photo;

import com.ourspace.common.exception.ApiException;
import com.ourspace.identity.repository.UserRepository;
import com.ourspace.pairing.repository.CoupleRepository;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.LocalDate;
import java.time.MonthDay;
import java.time.Year;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TimelineService {
    static final int DEFAULT_LIMIT = 20;
    static final int MAX_LIMIT = 50;
    private static final List<String> REACTION_TYPES = List.of("LOVE", "LIKE", "LAUGH", "SAD");

    private final PhotoRepository photos;
    private final PhotoReactionRepository reactions;
    private final CoupleRepository couples;
    private final UserRepository users;

    public TimelineService(PhotoRepository photos, PhotoReactionRepository reactions,
                           CoupleRepository couples, UserRepository users) {
        this.photos = photos;
        this.reactions = reactions;
        this.couples = couples;
        this.users = users;
    }

    @Transactional(readOnly = true)
    public PhotoPageResponse page(UUID userId, String cursor, int limit) {
        if (limit < 1 || limit > MAX_LIMIT) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PAGE_LIMIT", "Limit must be between 1 and 50.");
        }
        UUID coupleId = activeCoupleId(userId);
        Cursor position = decode(cursor);
        List<Photo> found = photos.findTimeline(
                coupleId,
                position != null,
                position == null ? Instant.EPOCH : position.createdAt(),
                position == null ? new UUID(0, 0) : position.id(),
                PageRequest.of(0, limit + 1));
        boolean hasMore = found.size() > limit;
        List<Photo> page = hasMore ? found.subList(0, limit) : found;
        String next = hasMore ? encode(page.get(page.size() - 1)) : null;
        return new PhotoPageResponse(toResponses(page), next);
    }

    @Transactional(readOnly = true)
    public OnThisDayResponse onThisDay(UUID userId, int offsetMinutes) {
        ZoneOffset offset = offset(offsetMinutes);
        LocalDate today = LocalDate.now(offset);
        MonthDay todayKey = MonthDay.from(today);
        boolean includeLeapDay = today.getMonthValue() == 2 && today.getDayOfMonth() == 28 && !Year.isLeap(today.getYear());
        UUID coupleId = activeCoupleId(userId);
        return new OnThisDayResponse(toResponses(photos.findByCoupleIdOrderByCreatedAtDesc(coupleId).stream()
                .filter(photo -> {
                    LocalDate day = photo.getCreatedAt().atOffset(offset).toLocalDate();
                    if (day.getYear() >= today.getYear()) return false;
                    MonthDay key = MonthDay.from(day);
                    if (key.equals(todayKey)) return true;
                    return includeLeapDay && day.getMonthValue() == 2 && day.getDayOfMonth() == 29;
                })
                .toList()));
    }

    public static ZoneOffset offset(int offsetMinutes) {
        if (offsetMinutes < -14 * 60 || offsetMinutes > 14 * 60) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_TIMEZONE", "Timezone offset is out of range.");
        }
        return ZoneOffset.ofTotalSeconds(offsetMinutes * 60);
    }

    @Transactional(readOnly = true)
    public TimelinePhotoResponse detail(UUID userId, UUID photoId) {
        return toResponses(List.of(visiblePhoto(userId, photoId))).get(0);
    }

    @Transactional
    public TimelinePhotoResponse setReaction(UUID userId, UUID photoId, String type) {
        String normalized = type == null ? "" : type.trim().toUpperCase();
        if (!REACTION_TYPES.contains(normalized)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_REACTION", "Reaction must be LOVE, LIKE, LAUGH, or SAD.");
        }
        Photo photo = visiblePhoto(userId, photoId);
        var id = new PhotoReactionId(photo.getId(), userId);
        var existing = reactions.findById(id);
        if (existing.isPresent()) {
            existing.get().replace(normalized);
        } else {
            reactions.save(new PhotoReaction(photo.getId(), userId, normalized));
        }
        reactions.flush();
        return toResponses(List.of(photo)).get(0);
    }

    @Transactional
    public TimelinePhotoResponse clearReaction(UUID userId, UUID photoId) {
        Photo photo = visiblePhoto(userId, photoId);
        reactions.deleteById(new PhotoReactionId(photo.getId(), userId));
        reactions.flush();
        return toResponses(List.of(photo)).get(0);
    }

    private Photo visiblePhoto(UUID userId, UUID photoId) {
        UUID coupleId = activeCoupleId(userId);
        Photo photo = photos.findById(photoId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found."));
        if (!photo.getCoupleId().equals(coupleId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found.");
        }
        return photo;
    }

    private UUID activeCoupleId(UUID userId) {
        return couples.findActiveCoupleByUserId(userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found."))
                .getId();
    }

    private List<TimelinePhotoResponse> toResponses(List<Photo> page) {
        if (page.isEmpty()) return List.of();
        var photoIds = page.stream().map(Photo::getId).toList();
        var senderIds = page.stream().map(Photo::getSenderId).collect(Collectors.toSet());
        Map<UUID, String> names = users.findAllById(senderIds).stream()
                .collect(Collectors.toMap(user -> user.getId(), user -> user.getDisplayName()));
        Map<UUID, List<ReactionResponse>> grouped = reactions.findByIdPhotoIdIn(photoIds).stream()
                .sorted(Comparator.comparing(PhotoReaction::getCreatedAt).thenComparing(PhotoReaction::getUserId))
                .collect(Collectors.groupingBy(PhotoReaction::getPhotoId, Collectors.mapping(
                        reaction -> new ReactionResponse(reaction.getUserId(), reaction.getReactionType()),
                        Collectors.toList())));
        return page.stream().map(photo -> new TimelinePhotoResponse(
                photo.getId(),
                photo.getCoupleId(),
                photo.getSenderId(),
                names.getOrDefault(photo.getSenderId(), ""),
                photo.getMimeType(),
                photo.getSizeBytes(),
                photo.getCreatedAt(),
                "/api/v1/photos/" + photo.getId() + "/image",
                photo.getNote(),
                grouped.getOrDefault(photo.getId(), List.of()))).toList();
    }

    private static String encode(Photo photo) {
        String raw = photo.getCreatedAt().toString() + "|" + photo.getId();
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    private static Cursor decode(String cursor) {
        if (cursor == null || cursor.isBlank()) return null;
        try {
            String raw = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8);
            int split = raw.lastIndexOf('|');
            if (split <= 0 || split == raw.length() - 1) throw new IllegalArgumentException();
            return new Cursor(Instant.parse(raw.substring(0, split)), UUID.fromString(raw.substring(split + 1)));
        } catch (RuntimeException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_CURSOR", "Timeline cursor is not valid.");
        }
    }

    private record Cursor(Instant createdAt, UUID id) {}
}
