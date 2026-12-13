package com.ourspace.album;

import com.ourspace.ai.LocalDrafts;
import com.ourspace.common.exception.ApiException;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import com.ourspace.photo.Photo;
import com.ourspace.photo.PhotoRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AlbumService {
    private static final Logger log = LoggerFactory.getLogger(AlbumService.class);
    private final AlbumRepository albums;
    private final AlbumPhotoRepository links;
    private final PhotoRepository photos;
    private final MemoryStoryRepository stories;
    private final ActiveCoupleAccess couples;

    public AlbumService(AlbumRepository albums, AlbumPhotoRepository links, PhotoRepository photos,
                        MemoryStoryRepository stories, ActiveCoupleAccess couples) {
        this.albums = albums;
        this.links = links;
        this.photos = photos;
        this.stories = stories;
        this.couples = couples;
    }

    @Transactional
    public AlbumDetail create(UUID userId, String title) {
        var couple = couples.require(userId);
        String clean = requireText(title, 80, "INVALID_ALBUM", "Album title is required.");
        Album album = albums.save(new Album(UUID.randomUUID(), couple.getId(), clean, userId));
        return detailOf(album, List.of());
    }

    @Transactional(readOnly = true)
    public AlbumPage list(UUID userId) {
        var couple = couples.require(userId);
        List<Album> found = albums.findByCoupleIdOrderByCreatedAtDesc(couple.getId());
        Map<UUID, Long> counts = new HashMap<>();
        if (!found.isEmpty()) {
            for (Object[] row : links.countByAlbumIds(found.stream().map(Album::getId).toList())) {
                counts.put((UUID) row[0], ((Number) row[1]).longValue());
            }
        }
        return new AlbumPage(found.stream()
                .map(album -> new AlbumSummary(album.getId(), album.getTitle(), album.getCreatedAt(),
                        counts.getOrDefault(album.getId(), 0L)))
                .toList());
    }

    @Transactional(readOnly = true)
    public AlbumDetail detail(UUID userId, UUID albumId) {
        Album album = visible(userId, albumId);
        return detailOf(album, links.findByIdAlbumIdOrderByAddedAtAsc(album.getId()));
    }

    @Transactional
    public AlbumDetail addPhoto(UUID userId, UUID albumId, UUID photoId) {
        Album album = visible(userId, albumId);
        requireSameCouplePhoto(album, photoId);
        var linkId = new AlbumPhotoId(album.getId(), photoId);
        if (!links.existsById(linkId)) links.save(new AlbumPhoto(album.getId(), photoId));
        return detailOf(album, links.findByIdAlbumIdOrderByAddedAtAsc(album.getId()));
    }

    @Transactional
    public AlbumDetail removePhoto(UUID userId, UUID albumId, UUID photoId) {
        Album album = visible(userId, albumId);
        links.deleteByIdAlbumIdAndIdPhotoId(album.getId(), photoId);
        links.flush();
        return detailOf(album, links.findByIdAlbumIdOrderByAddedAtAsc(album.getId()));
    }

    @Transactional
    public MemoryStoryResponse draftStory(UUID userId, UUID albumId, List<UUID> selectedPhotoIds, String notes, Boolean consent) {
        if (!Boolean.TRUE.equals(consent)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "CONSENT_REQUIRED", "Confirm before creating a memory draft.");
        }
        Album album = visible(userId, albumId);
        if (selectedPhotoIds == null || selectedPhotoIds.isEmpty() || selectedPhotoIds.size() > 20) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STORY_INPUT", "Choose between 1 and 20 photos.");
        }
        var inAlbum = links.findByIdAlbumIdOrderByAddedAtAsc(album.getId()).stream().map(AlbumPhoto::getPhotoId).toList();
        for (UUID photoId : selectedPhotoIds) {
            if (!inAlbum.contains(photoId)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "PHOTO_NOT_IN_ALBUM", "Every selected photo must already be in the album.");
            }
        }
        String note = notes == null ? "" : notes.trim();
        if (note.length() > 500) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STORY_INPUT", "Notes must be 500 characters or fewer.");
        }
        List<LocalDrafts.Moment> moments = new ArrayList<>();
        for (UUID photoId : selectedPhotoIds) {
            photos.findById(photoId).ifPresent(photo -> moments.add(new LocalDrafts.Moment(photo.getCreatedAt(), photo.getNote())));
        }
        String text = LocalDrafts.memory(album.getTitle(), moments, note);
        MemoryStory story = stories.save(new MemoryStory(UUID.randomUUID(), album.getCoupleId(), album.getId(), userId, text));
        log.info("Memory story draft created");
        return MemoryStoryResponse.from(story);
    }

    @Transactional(readOnly = true)
    public MemoryStoryResponse story(UUID userId, UUID storyId) {
        var couple = couples.require(userId);
        MemoryStory story = stories.findById(storyId)
                .filter(item -> item.getCoupleId().equals(couple.getId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "STORY_NOT_FOUND", "No memory story found."));
        return MemoryStoryResponse.from(story);
    }

    @Transactional
    public MemoryStoryResponse editStory(UUID userId, UUID storyId, String storyText) {
        var couple = couples.require(userId);
        MemoryStory story = stories.findById(storyId)
                .filter(item -> item.getCoupleId().equals(couple.getId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "STORY_NOT_FOUND", "No memory story found."));
        story.rewrite(requireText(storyText, 4000, "INVALID_STORY_INPUT", "Story text is required."));
        return MemoryStoryResponse.from(story);
    }

    private Album visible(UUID userId, UUID albumId) {
        var couple = couples.require(userId);
        return albums.findById(albumId)
                .filter(album -> album.getCoupleId().equals(couple.getId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "ALBUM_NOT_FOUND", "No album found."));
    }

    private void requireSameCouplePhoto(Album album, UUID photoId) {
        Photo photo = photos.findById(photoId)
                .filter(item -> item.getCoupleId().equals(album.getCoupleId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found."));
        if (!photo.getCoupleId().equals(album.getCoupleId())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "No photo found.");
        }
    }

    private AlbumDetail detailOf(Album album, List<AlbumPhoto> photosInAlbum) {
        List<AlbumPhotoItem> items = new ArrayList<>();
        for (AlbumPhoto link : photosInAlbum) {
            items.add(new AlbumPhotoItem(link.getPhotoId(), link.getAddedAt(),
                    "/api/v1/photos/" + link.getPhotoId() + "/image"));
        }
        return new AlbumDetail(album.getId(), album.getCoupleId(), album.getTitle(), album.getCreatedBy(),
                album.getCreatedAt(), items);
    }

    public static String requireText(String value, int max, String code, String message) {
        String clean = value == null ? "" : value.trim();
        if (clean.isEmpty() || clean.length() > max) {
            throw new ApiException(HttpStatus.BAD_REQUEST, code, message);
        }
        return clean;
    }

    public record AlbumSummary(UUID id, String title, Instant createdAt, long photoCount) {}
    public record AlbumPage(List<AlbumSummary> items) {}
    public record AlbumPhotoItem(UUID photoId, Instant addedAt, String imagePath) {}
    public record AlbumDetail(UUID id, UUID coupleId, String title, UUID createdBy, Instant createdAt,
                               List<AlbumPhotoItem> photos) {}
    public record MemoryStoryResponse(UUID id, UUID albumId, String storyText, String status, Instant createdAt) {
        static MemoryStoryResponse from(MemoryStory story) {
            return new MemoryStoryResponse(story.getId(), story.getAlbumId(), story.getStoryText(),
                    story.getStatus(), story.getCreatedAt());
        }
    }
}
