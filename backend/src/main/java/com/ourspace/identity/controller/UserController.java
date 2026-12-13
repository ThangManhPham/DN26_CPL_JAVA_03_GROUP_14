package com.ourspace.identity.controller;

import com.ourspace.identity.dto.*;
import com.ourspace.identity.service.IdentityService;
import com.ourspace.common.dto.ErrorResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.*;
import io.swagger.v3.oas.annotations.responses.*;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.util.UUID;

@RestController
@RequestMapping(value = "/api/v1/users", produces = MediaType.APPLICATION_JSON_VALUE)
@Tag(name = "Users")
@SecurityRequirement(name = "bearerAuth")
@ApiResponses({
    @ApiResponse(responseCode = "401", description = "UNAUTHORIZED",
            content = @Content(schema = @Schema(implementation = ErrorResponse.class)))
})
public class UserController {
    private final IdentityService identity;
    public UserController(IdentityService identity) { this.identity = identity; }

    @Operation(summary = "Get your profile")
    @GetMapping("/me")
    public UserResponse getMyProfile(@AuthenticationPrincipal Jwt jwt) {
        return identity.profile(UUID.fromString(jwt.getSubject()));
    }

    @Operation(summary = "Update your profile", description = "Only displayName and avatarKey may be changed. Explicit avatarKey:null clears the avatar.")
    @ApiResponses({
        @ApiResponse(responseCode = "200", description = "Profile updated",
                content = @Content(schema = @Schema(implementation = UserResponse.class))),
        @ApiResponse(responseCode = "422", description = "VALIDATION_ERROR",
                content = @Content(schema = @Schema(implementation = ErrorResponse.class)))
    })
    @PatchMapping(value = "/me", consumes = MediaType.APPLICATION_JSON_VALUE)
    public UserResponse updateMyProfile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody UpdateProfileRequest request) {
        return identity.update(UUID.fromString(jwt.getSubject()), request);
    }

    @Operation(summary = "Set your profile photo", description = "JPEG or PNG, up to 10 MB. Stored privately under avatars/{userId}/. Only you and your partner can read it.")
    @PostMapping(value = "/me/avatar", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public UserResponse uploadAvatar(@AuthenticationPrincipal Jwt jwt, @RequestPart("file") MultipartFile file) {
        return identity.uploadAvatar(UUID.fromString(jwt.getSubject()), file);
    }

    @Operation(summary = "Remove your profile photo")
    @DeleteMapping("/me/avatar")
    public UserResponse clearAvatar(@AuthenticationPrincipal Jwt jwt) {
        return identity.clearAvatar(UUID.fromString(jwt.getSubject()));
    }

    @Operation(summary = "Read a profile photo", description = "Caller must be the owner or their active partner. Outsiders receive 404. Response is image bytes, not a public URL.")
    @GetMapping(value = "/{userId}/avatar", produces = {MediaType.IMAGE_JPEG_VALUE, MediaType.IMAGE_PNG_VALUE})
    public ResponseEntity<byte[]> avatar(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID userId) {
        var image = identity.readAvatar(UUID.fromString(jwt.getSubject()), userId);
        return ResponseEntity.ok()
                .header(HttpHeaders.CACHE_CONTROL, "private, no-store")
                .contentType(MediaType.parseMediaType(image.mimeType()))
                .body(image.bytes());
    }
}
