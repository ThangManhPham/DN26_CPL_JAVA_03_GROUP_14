package com.ourspace.capsule;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SealedMessageRepository extends JpaRepository<SealedMessage, UUID> {
    List<SealedMessage> findByCoupleIdOrderByOpenOnAsc(UUID coupleId);
}
