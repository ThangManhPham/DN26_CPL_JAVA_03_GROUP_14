package com.ourspace.planner;

import com.ourspace.couplespace.dto.EventResponse;
import com.ourspace.security.SecurityUtils;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/date-plans")
public class DatePlanController {
    private final DatePlanService plans;

    public DatePlanController(DatePlanService plans) { this.plans = plans; }

    @GetMapping
    public DatePlanService.DatePlanPage list(Authentication auth) {
        return plans.list(SecurityUtils.resolveUserId(auth));
    }

    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<DatePlanService.DatePlanResponse> create(Authentication auth,
                                                                    @RequestBody DatePlanService.PlanInput body) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(plans.createManual(SecurityUtils.resolveUserId(auth), body));
    }

    @GetMapping("/{id}")
    public DatePlanService.DatePlanResponse get(Authentication auth, @PathVariable UUID id) {
        return plans.get(SecurityUtils.resolveUserId(auth), id);
    }

    @PatchMapping(value = "/{id}", consumes = MediaType.APPLICATION_JSON_VALUE)
    public DatePlanService.DatePlanResponse edit(Authentication auth, @PathVariable UUID id,
                                                  @RequestBody DatePlanService.PlanInput body) {
        return plans.edit(SecurityUtils.resolveUserId(auth), id, body);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(Authentication auth, @PathVariable UUID id) {
        plans.delete(SecurityUtils.resolveUserId(auth), id);
    }

    @PostMapping("/{id}/calendar")
    public ResponseEntity<EventResponse> toCalendar(Authentication auth, @PathVariable UUID id) {
        EventResponse event = plans.toCalendar(SecurityUtils.resolveUserId(auth), id);
        return ResponseEntity.status(HttpStatus.CREATED).body(event);
    }
}
