package com.ourspace.capsule;

import com.ourspace.security.SecurityUtils;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/sealed-messages")
public class SealedMessageController {
    private final SealedMessageService messages;

    public SealedMessageController(SealedMessageService messages) { this.messages = messages; }

    @GetMapping
    public SealedMessageService.SealedMessagePage list(Authentication auth,
            @RequestParam(defaultValue = "420") int offsetMinutes) {
        return messages.list(SecurityUtils.resolveUserId(auth), offsetMinutes);
    }

    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<SealedMessageService.SealedMessageResponse> create(Authentication auth,
            @RequestBody SealedMessageService.SealedMessageRequest body) {
        int offset = body.offsetMinutes() == null ? 420 : body.offsetMinutes();
        return ResponseEntity.status(HttpStatus.CREATED).body(messages.create(
                SecurityUtils.resolveUserId(auth), body.body(), body.openOn(), body.photoId(), offset));
    }
}
