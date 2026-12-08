package com.ourspace.planner;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DatePlanRepository extends JpaRepository<DatePlan, UUID> {
    List<DatePlan> findByCoupleIdOrderByUpdatedAtDesc(UUID coupleId);
}
