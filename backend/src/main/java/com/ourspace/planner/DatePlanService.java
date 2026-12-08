package com.ourspace.planner;

import com.ourspace.album.AlbumService;
import com.ourspace.common.exception.ApiException;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DatePlanService {
    private static final Logger log = LoggerFactory.getLogger(DatePlanService.class);
    static final String DISCLAIMER = "Gợi ý chưa kiểm chứng. Địa điểm và giờ mở cửa không được xác minh, và app không đặt chỗ.";
    private final DatePlanRepository plans;
    private final ActiveCoupleAccess couples;

    public DatePlanService(DatePlanRepository plans, ActiveCoupleAccess couples) {
        this.plans = plans;
        this.couples = couples;
    }

    @Transactional
    public DatePlanResponse createManual(UUID userId, PlanInput input) {
        var couple = couples.require(userId);
        Validated fields = validate(input, true);
        DatePlan plan = plans.save(new DatePlan(UUID.randomUUID(), couple.getId(), userId, fields.title(), fields.city(),
                fields.budget(), fields.currency(), fields.duration(), fields.interests(), fields.notes(), null, "MANUAL"));
        return DatePlanResponse.from(plan);
    }

    @Transactional(readOnly = true)
    public DatePlanPage list(UUID userId) {
        var couple = couples.require(userId);
        return new DatePlanPage(plans.findByCoupleIdOrderByUpdatedAtDesc(couple.getId()).stream()
                .map(DatePlanResponse::from).toList());
    }

    @Transactional(readOnly = true)
    public DatePlanResponse get(UUID userId, UUID id) {
        return DatePlanResponse.from(visible(userId, id));
    }

    @Transactional
    public DatePlanResponse edit(UUID userId, UUID id, PlanInput input) {
        DatePlan plan = visible(userId, id);
        Validated fields = validate(input, true);
        plan.edit(fields.title(), fields.city(), fields.budget(), fields.currency(), fields.duration(),
                fields.interests(), fields.notes());
        return DatePlanResponse.from(plan);
    }

    @Transactional
    public DatePlanResponse draftFromPrompt(UUID userId, PlanInput input) {
        if (!Boolean.TRUE.equals(input.consent())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "CONSENT_REQUIRED", "Confirm before asking for a date suggestion.");
        }
        var couple = couples.require(userId);
        Validated fields = validate(input, false);
        String suggestion = DISCLAIMER + " Dành khoảng " + fields.duration() + " phút ở " + fields.city()
                + ", ngân sách khoảng " + fields.budget() + " " + fields.currency()
                + ". Ý tưởng: một bữa ăn trong ngân sách và một hoạt động gắn với \"" + fields.interests() + "\".";
        DatePlan plan = plans.save(new DatePlan(UUID.randomUUID(), couple.getId(), userId, fields.title(), fields.city(),
                fields.budget(), fields.currency(), fields.duration(), fields.interests(), null, suggestion, "DRAFT"));
        log.info("Date plan draft created");
        return DatePlanResponse.from(plan);
    }

    private DatePlan visible(UUID userId, UUID id) {
        var couple = couples.require(userId);
        return plans.findById(id)
                .filter(plan -> plan.getCoupleId().equals(couple.getId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PLAN_NOT_FOUND", "No date plan found."));
    }

    private static Validated validate(PlanInput input, boolean titleRequired) {
        String city = AlbumService.requireText(input.city(), 80, "INVALID_PLAN", "City is required.");
        String interests = AlbumService.requireText(input.interests(), 500, "INVALID_PLAN", "Interests are required.");
        int budget = input.budgetAmount() == null ? -1 : input.budgetAmount();
        int duration = input.durationMinutes() == null ? 0 : input.durationMinutes();
        if (budget < 0 || budget > 100_000_000 || duration < 30 || duration > 1440) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Budget or duration is outside the allowed range.");
        }
        String currency = input.currency() == null || input.currency().isBlank() ? "VND" : input.currency().trim().toUpperCase();
        if (currency.length() != 3) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Currency must be a 3-letter code.");
        }
        String title = input.title() == null ? "" : input.title().trim();
        if (title.isEmpty()) title = titleRequired ? "" : "Gợi ý ở " + city;
        if (title.isEmpty() || title.length() > 120) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Title is required.");
        }
        String notes = input.notes() == null ? null : input.notes().trim();
        if (notes != null && notes.length() > 2000) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Notes are too long.");
        }
        if (notes != null && notes.isEmpty()) notes = null;
        return new Validated(title, city, budget, currency, duration, interests, notes);
    }

    public record PlanInput(String title, String city, Integer budgetAmount, String currency, Integer durationMinutes,
                             String interests, String notes, Boolean consent) {}
    private record Validated(String title, String city, int budget, String currency, int duration, String interests, String notes) {}
    public record DatePlanResponse(UUID id, UUID coupleId, UUID createdBy, String title, String city, int budgetAmount,
                                   String currency, int durationMinutes, String interests, String notes, String suggestion,
                                   String status, boolean verified, String disclaimer, Instant updatedAt) {
        static DatePlanResponse from(DatePlan plan) {
            return new DatePlanResponse(plan.getId(), plan.getCoupleId(), plan.getCreatedBy(), plan.getTitle(), plan.getCity(),
                    plan.getBudgetAmount(), plan.getCurrency(), plan.getDurationMinutes(), plan.getInterests(), plan.getNotes(),
                    plan.getSuggestion(), plan.getStatus(), false,
                    "DRAFT".equals(plan.getStatus()) ? DISCLAIMER : null, plan.getUpdatedAt());
        }
    }
    public record DatePlanPage(List<DatePlanResponse> items) {}
}
