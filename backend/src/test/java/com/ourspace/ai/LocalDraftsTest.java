package com.ourspace.ai;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;

class LocalDraftsTest {
    @Test void memoryUsesCaptionsAndDoesNotInventEvents() {
        String text = LocalDrafts.memory(
                "Mưa",
                List.of(new LocalDrafts.Moment(Instant.parse("2025-11-12T03:00:00Z"), "tan học rồi")),
                "biển");
        assertThat(text).contains("Mưa", "tan học rồi", "12/11/2025", "biển");
        assertThat(text).doesNotContain("nhà hàng", "quán");
    }

    @Test void datePlanSplitsTimeAndMoneyAcrossStops() {
        String text = LocalDrafts.datePlan("Huế", 300_000, "VND", 180, "ăn và đi bộ", "chỗ yên");
        assertThat(text).contains("Huế", "300.000đ", "1.", "2.", "3.", "chỗ yên");
        assertThat(text).contains("bữa gần đó");
        assertThat(text).contains("đi bộ một vòng");
        assertThat(text).doesNotContain("4.");
    }

    @Test void datePlanNamesTheRestaurantsChosenOnTheMap() {
        String text = LocalDrafts.datePlan("Huế", 300_000, "VND", 180, "ăn", null,
                java.util.List.of(new LocalDrafts.PlaceStop("Cơm hến", "Nguyễn Sinh Cung")));
        assertThat(text).contains("Cơm hến", "Nguyễn Sinh Cung", "không có điểm review");
    }
}
