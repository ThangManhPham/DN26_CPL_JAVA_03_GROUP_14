package com.ourspace.album;

import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MemoryStoryRepository extends JpaRepository<MemoryStory, UUID> {}
