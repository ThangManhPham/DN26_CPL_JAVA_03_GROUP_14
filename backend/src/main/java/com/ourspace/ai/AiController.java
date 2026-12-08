package com.ourspace.ai;

import com.ourspace.album.AlbumService;
import com.ourspace.planner.DatePlanService;
import com.ourspace.security.SecurityUtils;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/ai")
public class AiController {
    private final AlbumService albums;
    private final DatePlanService plans;

    public AiController(AlbumService albums, DatePlanService plans) {
        this.albums = albums;
        this.plans = plans;
    }

    @PostMapping(value = "/memory-stories", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<AlbumService.MemoryStoryResponse> memoryStory(Authentication auth, @RequestBody StoryRequest body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(albums.draftStory(
                SecurityUtils.resolveUserId(auth), body.albumId(), body.selectedPhotoIds(), body.notes(), body.consent()));
    }

    @GetMapping("/memory-stories/{id}")
    public AlbumService.MemoryStoryResponse memoryStory(Authentication auth, @PathVariable UUID id) {
        return albums.story(SecurityUtils.resolveUserId(auth), id);
    }

    @PatchMapping(value = "/memory-stories/{id}", consumes = MediaType.APPLICATION_JSON_VALUE)
    public AlbumService.MemoryStoryResponse editStory(Authentication auth, @PathVariable UUID id, @RequestBody StoryEdit body) {
        return albums.editStory(SecurityUtils.resolveUserId(auth), id, body.storyText());
    }

    @PostMapping(value = "/date-plans", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<DatePlanService.DatePlanResponse> datePlan(Authentication auth,
                                                                      @RequestBody DatePlanService.PlanInput body) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(plans.draftFromPrompt(SecurityUtils.resolveUserId(auth), body));
    }

    public record StoryRequest(UUID albumId, List<UUID> selectedPhotoIds, String notes, Boolean consent) {}
    public record StoryEdit(String storyText) {}
}
