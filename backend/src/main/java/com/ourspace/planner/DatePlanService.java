package com.ourspace.planner;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.ourspace.ai.DatePlanAiClient;
import com.ourspace.ai.LocalDrafts;
import com.ourspace.album.AlbumService;
import com.ourspace.common.exception.ApiException;
import com.ourspace.couplespace.dto.EventRequest;
import com.ourspace.couplespace.dto.EventResponse;
import com.ourspace.couplespace.service.CalendarService;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class DatePlanService {
    private static final Logger log = LoggerFactory.getLogger(DatePlanService.class);
    static final String DISCLAIMER = "Gợi ý chưa kiểm chứng. Quán trên bản đồ là vị trí thật từ OpenStreetMap, không có điểm review, và app không đặt chỗ.";
    static final String AI_DISCLAIMER = "Gợi ý từ AI, chưa kiểm chứng. Giờ mở cửa/quán cụ thể có thể sai. App không đặt chỗ.";
    private static final ZoneId PLAN_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final DateTimeFormatter PLAN_DAY = DateTimeFormatter.ISO_LOCAL_DATE;
    private static final TypeReference<List<PlanStep>> STEPS_TYPE = new TypeReference<>() {};

    private final DatePlanRepository plans;
    private final ActiveCoupleAccess couples;
    private final ObjectMapper json;
    private final DatePlanAiClient ai;
    private final PlaceSearchService places;
    private final CalendarService calendar;
    private final boolean attachPlaces;

    public DatePlanService(DatePlanRepository plans, ActiveCoupleAccess couples, ObjectMapper json, DatePlanAiClient ai,
                           PlaceSearchService places, CalendarService calendar,
                           @Value("${ourspace.planner.attach-places:true}") boolean attachPlaces) {
        this.plans = plans;
        this.couples = couples;
        this.json = json;
        this.ai = ai;
        this.places = places;
        this.calendar = calendar;
        this.attachPlaces = attachPlaces;
    }

    @Transactional
    public DatePlanResponse createManual(UUID userId, PlanInput input) {
        var couple = couples.require(userId);
        Validated fields = validate(input, true);
        String itinerary = writeSteps(fields.steps());
        DatePlan plan = plans.save(new DatePlan(UUID.randomUUID(), couple.getId(), userId, fields.title(), fields.city(),
                fields.budget(), fields.currency(), fields.duration(), fields.interests(), fields.notes(), null,
                itinerary, "MANUAL"));
        return DatePlanResponse.from(plan, fields.steps());
    }

    @Transactional(readOnly = true)
    public DatePlanPage list(UUID userId) {
        var couple = couples.require(userId);
        return new DatePlanPage(plans.findByCoupleIdOrderByUpdatedAtDesc(couple.getId()).stream()
                .map(plan -> DatePlanResponse.from(plan, readSteps(plan.getItineraryJson()))).toList());
    }

    @Transactional(readOnly = true)
    public DatePlanResponse get(UUID userId, UUID id) {
        DatePlan plan = visible(userId, id);
        return DatePlanResponse.from(plan, readSteps(plan.getItineraryJson()));
    }

    @Transactional
    public DatePlanResponse edit(UUID userId, UUID id, PlanInput input) {
        DatePlan plan = visible(userId, id);
        if (input.version() == null || input.version() != plan.getVersion()) {
            throw conflict();
        }
        Validated fields = validate(input, true);
        String itinerary = writeSteps(fields.steps());
        try {
            plan.edit(fields.title(), fields.city(), fields.budget(), fields.currency(), fields.duration(),
                    fields.interests(), fields.notes(), itinerary);
            plans.saveAndFlush(plan);
        } catch (ObjectOptimisticLockingFailureException error) {
            throw conflict();
        }
        return DatePlanResponse.from(plan, fields.steps());
    }

    @Transactional
    public void delete(UUID userId, UUID id) {
        plans.delete(visible(userId, id));
    }

    @Transactional
    public EventResponse toCalendar(UUID userId, UUID id) {
        DatePlan plan = visible(userId, id);
        if (plan.getCalendarEventId() != null) {
            try {
                return calendar.get(userId, plan.getCalendarEventId());
            } catch (ApiException error) {
                if (!"EVENT_NOT_FOUND".equals(error.code())) throw error;
            }
        }
        EventResponse created = calendar.create(userId, eventFrom(plan));
        plan.setCalendarEventId(created.id());
        plans.saveAndFlush(plan);
        return created;
    }

    @Transactional
    public DatePlanResponse draftFromPrompt(UUID userId, PlanInput input) {
        if (!Boolean.TRUE.equals(input.consent())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "CONSENT_REQUIRED", "Confirm before asking for a date suggestion.");
        }
        var couple = couples.require(userId);
        Validated fields = validate(input, false);
        List<LocalDrafts.PlaceStop> places = chosenPlaces(input.places());
        String title = fields.title();
        String suggestion;
        List<PlanStep> steps;
        boolean usedAi = false;
        var remote = ai.draft(fields.city(), fields.duration(), fields.budget(), fields.interests(),
                fields.notes(), input.places());
        if (remote.isPresent()) {
            usedAi = true;
            DatePlanAiClient.Draft draft = remote.get();
            suggestion = clip(draft.summary(), 2000);
            if (suggestion == null) suggestion = draft.summary();
            if (draft.title() != null && !draft.title().isBlank()) {
                String nextTitle = clip(draft.title(), 120);
                if (nextTitle != null) title = nextTitle;
            }
            steps = fields.steps().isEmpty() ? normalizeSteps(draft.steps()) : fields.steps();
        } else {
            suggestion = LocalDrafts.datePlan(fields.city(), fields.budget(), fields.currency(),
                    fields.duration(), fields.interests(), fields.notes(), places);
            steps = fields.steps().isEmpty()
                    ? draftSteps(fields.duration(), fields.interests(), places, input.places())
                    : fields.steps();
        }
        if (fields.steps().isEmpty()) {
            steps = attachVenues(userId, fields.city(), steps);
        }
        String itinerary = writeSteps(steps);
        DatePlan plan = new DatePlan(UUID.randomUUID(), couple.getId(), userId, title, fields.city(),
                fields.budget(), fields.currency(), fields.duration(), fields.interests(), fields.notes(), suggestion,
                itinerary, "DRAFT");
        if (!Boolean.FALSE.equals(input.persist())) {
            plans.save(plan);
            log.info("Date plan draft created");
        }
        return DatePlanResponse.from(plan, steps, usedAi);
    }

    private DatePlan visible(UUID userId, UUID id) {
        var couple = couples.require(userId);
        return plans.findById(id)
                .filter(plan -> plan.getCoupleId().equals(couple.getId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PLAN_NOT_FOUND", "No date plan found."));
    }

    private Validated validate(PlanInput input, boolean titleRequired) {
        String city = AlbumService.requireText(input.city(), 80, "INVALID_PLAN", "City is required.");
        String interests = input.interests() == null ? "" : input.interests().trim();
        if (interests.length() > 500) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Interests are too long.");
        }
        int budget = input.budgetAmount() == null ? 0 : input.budgetAmount();
        int duration = input.durationMinutes() == null || input.durationMinutes() == 0 ? 120 : input.durationMinutes();
        PlanPromptParser.Hint hint = PlanPromptParser.parse(interests);
        if (budget <= 0 && hint.budgetVnd() != null) budget = hint.budgetVnd();
        boolean durationDefault = input.durationMinutes() == null
                || input.durationMinutes() == 0
                || input.durationMinutes() == 120;
        if (durationDefault && hint.durationMinutes() != null) duration = hint.durationMinutes();
        if (budget < 0 || budget > 100_000_000 || duration < 30 || duration > 10_080) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Duration is outside the allowed range.");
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
        return new Validated(title, city, budget, currency, duration, interests, notes, normalizeSteps(input.steps()));
    }

    private List<PlanStep> normalizeSteps(List<PlanStep> raw) {
        if (raw == null || raw.isEmpty()) return List.of();
        if (raw.size() > 36) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "A plan can have at most 36 to-do stops.");
        }
        List<PlanStep> steps = new ArrayList<>();
        for (PlanStep step : raw) {
            if (step == null) continue;
            String task = step.task() == null ? "" : step.task().trim();
            if (task.isEmpty()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Each to-do needs a task.");
            }
            if (task.length() > 120) task = task.substring(0, 120);
            String date = normalizeDate(step.date());
            String time = normalizeTime(step.time());
            String placeName = clip(step.placeName(), 80);
            String address = clip(step.address(), 160);
            String id = step.id() == null || step.id().isBlank() ? UUID.randomUUID().toString() : step.id().trim();
            steps.add(new PlanStep(id, date, time, task, placeName, address, step.lat(), step.lon(),
                    Boolean.TRUE.equals(step.done())));
        }
        steps.sort(Comparator
                .comparing(PlanStep::date, Comparator.nullsLast(String::compareTo))
                .thenComparing(PlanStep::time, Comparator.nullsLast(String::compareTo)));
        return List.copyOf(steps);
    }

    private static String normalizeDate(String raw) {
        String fallback = LocalDate.now(PLAN_ZONE).format(PLAN_DAY);
        if (raw == null || raw.isBlank()) return fallback;
        try {
            return LocalDate.parse(raw.trim(), PLAN_DAY).format(PLAN_DAY);
        } catch (DateTimeParseException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "To-do date must use YYYY-MM-DD.");
        }
    }

    private static String normalizeTime(String raw) {
        if (raw == null || raw.isBlank()) return "18:00";
        String text = raw.trim();
        if (text.matches("^\\d:[0-5]\\d$")) text = "0" + text;
        if (!text.matches("^([01]\\d|2[0-3]):[0-5]\\d$")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "To-do time must use HH:mm.");
        }
        return text;
    }

    private static String clip(String value, int max) {
        if (value == null) return null;
        String text = value.trim();
        if (text.isEmpty()) return null;
        return text.length() > max ? text.substring(0, max) : text;
    }

    private String writeSteps(List<PlanStep> steps) {
        if (steps == null || steps.isEmpty()) return null;
        try {
            return json.writeValueAsString(steps);
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLAN", "Could not save the to-do list.");
        }
    }

    private List<PlanStep> readSteps(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        try {
            List<PlanStep> steps = json.readValue(raw, STEPS_TYPE);
            return steps == null ? List.of() : List.copyOf(steps);
        } catch (Exception ex) {
            return List.of();
        }
    }

    private static List<PlanStep> draftSteps(int durationMinutes, String interests,
                                             List<LocalDrafts.PlaceStop> namedPlaces,
                                             List<ChosenPlace> rawPlaces) {
        int stops = durationMinutes <= 90 ? 2 : durationMinutes <= 240 ? 3 : 4;
        int baseMinutes = durationMinutes / stops;
        int startHour = 18;
        int startMinute = 0;
        List<String> tags = new ArrayList<>(PlanPromptParser.activityPhrases(interests));
        if (tags.isEmpty()) tags.addAll(List.of("cà phê", "ăn tối", "đi dạo"));
        int dayCount = Math.max(1, (durationMinutes + 1439) / 1440);
        LocalDate firstDay = LocalDate.now(PLAN_ZONE);
        List<PlanStep> steps = new ArrayList<>();
        for (int i = 0; i < stops; i++) {
            int dayIndex = dayCount == 1 ? 0 : (i * dayCount) / stops;
            String date = firstDay.plusDays(dayIndex).format(PLAN_DAY);
            int minutes = baseMinutes + (i == stops - 1 ? durationMinutes % stops : 0);
            int total = startHour * 60 + startMinute + (i % Math.max(1, stops / dayCount)) * baseMinutes;
            String time = String.format("%02d:%02d", (total / 60) % 24, total % 60);
            String task = tags.get(i % tags.size());
            String placeName = null;
            String address = null;
            Double lat = null;
            Double lon = null;
            if (rawPlaces != null && i < rawPlaces.size() && rawPlaces.get(i) != null) {
                ChosenPlace place = rawPlaces.get(i);
                placeName = clip(place.name(), 80);
                address = clip(place.address(), 160);
                lat = place.lat();
                lon = place.lon();
            } else if (namedPlaces != null && i < namedPlaces.size()) {
                placeName = namedPlaces.get(i).name();
                address = namedPlaces.get(i).address();
            }
            steps.add(new PlanStep(UUID.randomUUID().toString(), date, time, task, placeName, address, lat, lon, false));
        }
        return List.copyOf(steps);
    }

    private static List<LocalDrafts.PlaceStop> chosenPlaces(List<ChosenPlace> places) {
        List<LocalDrafts.PlaceStop> chosen = new ArrayList<>();
        if (places == null) return chosen;
        for (ChosenPlace place : places) {
            if (place == null || place.name() == null || place.name().isBlank()) continue;
            String name = place.name().trim();
            String address = place.address() == null ? "" : place.address().trim();
            if (name.length() > 80) name = name.substring(0, 80);
            if (address.length() > 160) address = address.substring(0, 160);
            chosen.add(new LocalDrafts.PlaceStop(name, address));
            if (chosen.size() == 3) break;
        }
        return chosen;
    }

    private List<PlanStep> attachVenues(UUID userId, String city, List<PlanStep> steps) {
        if (!attachPlaces || steps == null || steps.isEmpty() || city == null || city.isBlank()) return steps;
        Set<String> used = new HashSet<>();
        List<PlanStep> filled = new ArrayList<>();
        int lookups = 0;
        for (PlanStep step : steps) {
            if (step.lat() != null && step.lon() != null) {
                filled.add(step);
                continue;
            }
            if (lookups >= 3) {
                filled.add(step);
                continue;
            }
            lookups++;
            PlaceSearchService.Place venue = firstVenue(userId, city, step, used);
            if (venue == null) {
                filled.add(step);
                continue;
            }
            used.add(venue.id());
            filled.add(new PlanStep(step.id(), step.date(), step.time(), step.task(),
                    clip(venue.name(), 80), clip(venue.address(), 160), venue.lat(), venue.lon(), step.done()));
        }
        return List.copyOf(filled);
    }

    private PlaceSearchService.Place firstVenue(UUID userId, String city, PlanStep step, Set<String> used) {
        String named = step.placeName();
        String task = step.task();
        try {
            PlaceSearchService.PlacePage page;
            if (named != null && !named.isBlank()) {
                page = places.search(userId, city, null, named);
            } else {
                page = places.search(userId, city, task, null);
            }
            if (page.items() != null) {
                for (PlaceSearchService.Place place : page.items()) {
                    if (place != null && !used.contains(place.id())) return place;
                }
            }
            if (named != null && !named.isBlank() && task != null && !task.isBlank()) {
                page = places.search(userId, city, task, null);
                if (page.items() != null) {
                    for (PlaceSearchService.Place place : page.items()) {
                        if (place != null && !used.contains(place.id())) return place;
                    }
                }
            }
        } catch (ApiException ignored) {
            return null;
        }
        return null;
    }

    public record PlanStep(String id, String date, String time, String task, String placeName, String address,
                           Double lat, Double lon, Boolean done) {}
    public record ChosenPlace(String name, String address, Double lat, Double lon) {}
    public record PlanInput(String title, String city, Integer budgetAmount, String currency, Integer durationMinutes,
                             String interests, String notes, Boolean consent, List<ChosenPlace> places,
                             List<PlanStep> steps, Long version, Boolean persist) {}
    private record Validated(String title, String city, int budget, String currency, int duration, String interests,
                             String notes, List<PlanStep> steps) {}
    public record DatePlanResponse(UUID id, UUID coupleId, UUID createdBy, String title, String city, int budgetAmount,
                                   String currency, int durationMinutes, String interests, String notes, String suggestion,
                                   String status, boolean verified, String disclaimer, Instant updatedAt, long version,
                                   List<PlanStep> steps, boolean aiUsed, UUID calendarEventId) {
        static DatePlanResponse from(DatePlan plan, List<PlanStep> steps) {
            return from(plan, steps, false);
        }

        static DatePlanResponse from(DatePlan plan, List<PlanStep> steps, boolean usedAi) {
            String disclaimer = null;
            if ("DRAFT".equals(plan.getStatus())) {
                disclaimer = usedAi ? AI_DISCLAIMER : DISCLAIMER;
            }
            return new DatePlanResponse(plan.getId(), plan.getCoupleId(), plan.getCreatedBy(), plan.getTitle(), plan.getCity(),
                    plan.getBudgetAmount(), plan.getCurrency(), plan.getDurationMinutes(), plan.getInterests(), plan.getNotes(),
                    plan.getSuggestion(), plan.getStatus(), false, disclaimer, plan.getUpdatedAt(), plan.getVersion(),
                    steps == null ? List.of() : steps, usedAi, plan.getCalendarEventId());
        }
    }
    public record DatePlanPage(List<DatePlanResponse> items) {}

    private EventRequest eventFrom(DatePlan plan) {
        List<PlanStep> steps = readSteps(plan.getItineraryJson());
        LocalDateTime start = LocalDate.now(PLAN_ZONE).atTime(18, 0);
        LocalDateTime end = start.plusHours(2);
        if (!steps.isEmpty()) {
            LocalDateTime earliest = null;
            LocalDateTime latest = null;
            for (PlanStep step : steps) {
                LocalDateTime at = stepDateTime(step);
                if (at == null) continue;
                if (earliest == null || at.isBefore(earliest)) earliest = at;
                if (latest == null || at.isAfter(latest)) latest = at;
            }
            if (earliest != null) {
                start = earliest;
                end = (latest == null ? earliest : latest).plusHours(1);
                if (!end.isAfter(start)) end = start.plusHours(1);
            }
        }
        String title = clip(plan.getTitle(), 150);
        if (title == null) title = "Buổi hẹn";
        return new EventRequest(title, calendarDescription(plan, steps),
                start.atZone(PLAN_ZONE).toInstant(), end.atZone(PLAN_ZONE).toInstant(), PLAN_ZONE.getId());
    }

    private static LocalDateTime stepDateTime(PlanStep step) {
        try {
            LocalDate date = LocalDate.parse(step.date(), PLAN_DAY);
            LocalTime time = LocalTime.parse(step.time());
            return LocalDateTime.of(date, time);
        } catch (RuntimeException error) {
            return null;
        }
    }

    private static String calendarDescription(DatePlan plan, List<PlanStep> steps) {
        StringBuilder text = new StringBuilder();
        text.append("Kế hoạch hẹn ở ").append(plan.getCity()).append('\n');
        for (PlanStep step : steps) {
            text.append('\n').append(step.time()).append("  ").append(step.task());
            if (step.placeName() != null && !step.placeName().isBlank()) {
                text.append(" — ").append(step.placeName());
                if (step.address() != null && !step.address().isBlank()) {
                    text.append(", ").append(step.address());
                }
            }
        }
        return clip(text.toString().trim(), 2000);
    }

    private static ApiException conflict() {
        return new ApiException(HttpStatus.CONFLICT, "PLAN_CONFLICT",
                "Người ấy vừa lưu kế hoạch này. Tải bản mới rồi sửa tiếp.");
    }
}
