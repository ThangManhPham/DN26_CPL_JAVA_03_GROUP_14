package com.ourspace.chat;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoupleMessageRepository extends JpaRepository<CoupleMessage, UUID> {
    List<CoupleMessage> findTop100ByCoupleIdOrderByCreatedAtDesc(UUID coupleId);
}
