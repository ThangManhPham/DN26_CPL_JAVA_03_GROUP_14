package com.ourspace.chat;

import com.ourspace.common.exception.ApiException;
import com.ourspace.identity.repository.UserRepository;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ChatService {
    private final CoupleMessageRepository messages;
    private final UserRepository users;
    private final ActiveCoupleAccess couples;

    public ChatService(CoupleMessageRepository messages, UserRepository users, ActiveCoupleAccess couples) {
        this.messages = messages;
        this.users = users;
        this.couples = couples;
    }

    @Transactional(readOnly = true)
    public MessagePage list(UUID userId) {
        var couple = couples.require(userId);
        List<CoupleMessage> found = new ArrayList<>(messages.findTop100ByCoupleIdOrderByCreatedAtDesc(couple.getId()));
        Collections.reverse(found);
        Map<UUID, String> names = users.findAllById(found.stream().map(CoupleMessage::getSenderId).collect(Collectors.toSet()))
                .stream().collect(Collectors.toMap(user -> user.getId(), user -> user.getDisplayName()));
        return new MessagePage(found.stream().map(message -> MessageResponse.from(message, names)).toList());
    }

    @Transactional
    public MessageResponse send(UUID userId, String body) {
        var couple = couples.require(userId);
        String text = body == null ? "" : body.trim();
        if (text.isEmpty() || text.length() > 1000) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_MESSAGE", "Write a message up to 1000 characters.");
        }
        CoupleMessage saved = messages.save(new CoupleMessage(UUID.randomUUID(), couple.getId(), userId, text));
        String name = users.findById(userId).map(user -> user.getDisplayName()).orElse("");
        return MessageResponse.from(saved, Map.of(userId, name));
    }

    public record MessageResponse(UUID id, UUID senderId, String senderDisplayName, String body, Instant createdAt) {
        static MessageResponse from(CoupleMessage message, Map<UUID, String> names) {
            return new MessageResponse(message.getId(), message.getSenderId(),
                    names.getOrDefault(message.getSenderId(), ""), message.getBody(), message.getCreatedAt());
        }
    }

    public record MessagePage(List<MessageResponse> items) {}
    public record MessageRequest(String body) {}
}
