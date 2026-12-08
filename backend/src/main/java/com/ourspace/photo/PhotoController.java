package com.ourspace.photo;

import com.ourspace.security.SecurityUtils;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/photos")
public class PhotoController {
    private final PhotoService service;
    private final TimelineService timeline;

    public PhotoController(PhotoService service, TimelineService timeline) {
        this.service = service;
        this.timeline = timeline;
    }

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<PhotoResponse> upload(Authentication auth,
            @RequestHeader("Idempotency-Key") UUID requestId,
            @RequestPart("file") MultipartFile file,
            @RequestParam(value = "note", required = false) String note) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.upload(SecurityUtils.resolveUserId(auth), requestId, file, note));
    }

    @GetMapping("/on-this-day")
    public OnThisDayResponse onThisDay(Authentication auth,
            @RequestParam(defaultValue = "420") int offsetMinutes) {
        return timeline.onThisDay(SecurityUtils.resolveUserId(auth), offsetMinutes);
    }

    @GetMapping
    public PhotoPageResponse list(Authentication auth,
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "20") int limit) {
        return timeline.page(SecurityUtils.resolveUserId(auth), cursor, limit);
    }

    @GetMapping("/latest")
    public PhotoResponse latest(Authentication auth) {
        return service.latest(SecurityUtils.resolveUserId(auth));
    }

    @GetMapping("/{id}")
    public TimelinePhotoResponse detail(Authentication auth, @PathVariable UUID id) {
        return timeline.detail(SecurityUtils.resolveUserId(auth), id);
    }

    @PutMapping(value = "/{id}/reaction", consumes = MediaType.APPLICATION_JSON_VALUE)
    public TimelinePhotoResponse react(Authentication auth, @PathVariable UUID id, @RequestBody ReactionRequest body) {
        return timeline.setReaction(SecurityUtils.resolveUserId(auth), id, body.type());
    }

    @DeleteMapping("/{id}/reaction")
    public TimelinePhotoResponse clearReaction(Authentication auth, @PathVariable UUID id) {
        return timeline.clearReaction(SecurityUtils.resolveUserId(auth), id);
    }

    @GetMapping("/{id}/image")
    public ResponseEntity<byte[]> image(Authentication auth, @PathVariable UUID id) {
        Photo photo = service.image(SecurityUtils.resolveUserId(auth), id);
        return ResponseEntity.ok()
                .header(HttpHeaders.CACHE_CONTROL, "private, no-store")
                .contentType(MediaType.parseMediaType(photo.getMimeType()))
                .body(service.read(photo));
    }
}
