package com.ourspace.planner;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "date_plans")
public class DatePlan {
    @Id private UUID id;
    @Column(name = "couple_id", nullable = false) private UUID coupleId;
    @Column(name = "created_by", nullable = false) private UUID createdBy;
    @Column(nullable = false, length = 120) private String title;
    @Column(nullable = false, length = 80) private String city;
    @Column(name = "budget_amount", nullable = false) private int budgetAmount;
    @Column(nullable = false, length = 3) private String currency;
    @Column(name = "duration_minutes", nullable = false) private int durationMinutes;
    @Column(nullable = false, length = 500) private String interests;
    @Column(length = 2000) private String notes;
    @Column(length = 2000) private String suggestion;
    @Column(name = "itinerary_json") private String itineraryJson;
    @Column(nullable = false, length = 20) private String status;
    @Column(name = "created_at", nullable = false) private Instant createdAt;
    @Column(name = "updated_at", nullable = false) private Instant updatedAt;
    @Column(name = "calendar_event_id")
    private UUID calendarEventId;
    @Version
    @Column(nullable = false)
    private long version;

    protected DatePlan() {}

    public DatePlan(UUID id, UUID coupleId, UUID createdBy, String title, String city, int budgetAmount,
                    String currency, int durationMinutes, String interests, String notes, String suggestion,
                    String itineraryJson, String status) {
        this.id = id;
        this.coupleId = coupleId;
        this.createdBy = createdBy;
        this.title = title;
        this.city = city;
        this.budgetAmount = budgetAmount;
        this.currency = currency;
        this.durationMinutes = durationMinutes;
        this.interests = interests;
        this.notes = notes;
        this.suggestion = suggestion;
        this.itineraryJson = itineraryJson;
        this.status = status;
        this.createdAt = Instant.now();
        this.updatedAt = this.createdAt;
    }

    public UUID getId() { return id; }
    public UUID getCoupleId() { return coupleId; }
    public UUID getCreatedBy() { return createdBy; }
    public String getTitle() { return title; }
    public String getCity() { return city; }
    public int getBudgetAmount() { return budgetAmount; }
    public String getCurrency() { return currency; }
    public int getDurationMinutes() { return durationMinutes; }
    public String getInterests() { return interests; }
    public String getNotes() { return notes; }
    public String getSuggestion() { return suggestion; }
    public String getItineraryJson() { return itineraryJson; }
    public String getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public long getVersion() { return version; }
    public UUID getCalendarEventId() { return calendarEventId; }
    public void setCalendarEventId(UUID calendarEventId) { this.calendarEventId = calendarEventId; }

    public void edit(String title, String city, int budgetAmount, String currency, int durationMinutes,
                     String interests, String notes, String itineraryJson) {
        this.title = title;
        this.city = city;
        this.budgetAmount = budgetAmount;
        this.currency = currency;
        this.durationMinutes = durationMinutes;
        this.interests = interests;
        this.notes = notes;
        this.itineraryJson = itineraryJson;
        this.updatedAt = Instant.now();
    }
}
