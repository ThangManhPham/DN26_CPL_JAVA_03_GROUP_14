package com.ourspace.album;

import com.ourspace.security.SecurityUtils;
import java.util.List;
import java.util.UUID;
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
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/albums")
public class AlbumController {
    private final AlbumService albums;

    public AlbumController(AlbumService albums) { this.albums = albums; }

    @GetMapping
    public AlbumService.AlbumPage list(Authentication auth) {
        return albums.list(SecurityUtils.resolveUserId(auth));
    }

    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<AlbumService.AlbumDetail> create(Authentication auth, @RequestBody CreateAlbumRequest body) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(albums.create(SecurityUtils.resolveUserId(auth), body.title()));
    }

    @GetMapping("/{id}")
    public AlbumService.AlbumDetail detail(Authentication auth, @PathVariable UUID id) {
        return albums.detail(SecurityUtils.resolveUserId(auth), id);
    }

    @PutMapping("/{id}/photos/{photoId}")
    public AlbumService.AlbumDetail addPhoto(Authentication auth, @PathVariable UUID id, @PathVariable UUID photoId) {
        return albums.addPhoto(SecurityUtils.resolveUserId(auth), id, photoId);
    }

    @DeleteMapping("/{id}/photos/{photoId}")
    public AlbumService.AlbumDetail removePhoto(Authentication auth, @PathVariable UUID id, @PathVariable UUID photoId) {
        return albums.removePhoto(SecurityUtils.resolveUserId(auth), id, photoId);
    }

    public record CreateAlbumRequest(String title) {}
}
