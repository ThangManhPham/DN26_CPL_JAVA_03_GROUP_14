package com.ourspace.chat;

import com.ourspace.security.SecurityUtils;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/messages")
public class ChatController {
    private final ChatService chat;

    public ChatController(ChatService chat) { this.chat = chat; }

    @GetMapping
    public ChatService.MessagePage list(Authentication auth) {
        return chat.list(SecurityUtils.resolveUserId(auth));
    }

    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ChatService.MessageResponse> send(Authentication auth,
                                                             @RequestBody ChatService.MessageRequest body) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(chat.send(SecurityUtils.resolveUserId(auth), body.body()));
    }
}
