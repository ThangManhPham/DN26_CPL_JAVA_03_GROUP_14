package com.ourspace.planner;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class PlanPromptParserTest {
    @Test void readsBudgetAndTwoDaysFromFreeText() {
        var hint = PlanPromptParser.parse("2 triệu vnd , rảnh 2 ngày , thích ăn uống , khám phá");
        assertThat(hint.budgetVnd()).isEqualTo(2_000_000);
        assertThat(hint.durationMinutes()).isEqualTo(2_880);
    }

    @Test void activityListHasNoBudgetOrDuration() {
        var hint = PlanPromptParser.parse("Starbucks, đánh bida, ăn tối nhà hàng, dạo hồ Gươm");
        assertThat(hint.budgetVnd()).isNull();
        assertThat(hint.durationMinutes()).isNull();
    }

    @Test void readsHours() {
        assertThat(PlanPromptParser.parse("rảnh 3 tiếng cà phê").durationMinutes()).isEqualTo(180);
    }

    @Test void activityPhrasesDropMoneyAndDays() {
        assertThat(PlanPromptParser.activityPhrases("2 triệu vnd , rảnh 2 ngày , thích ăn uống , khám phá"))
                .containsExactly("thích ăn uống", "khám phá");
        assertThat(PlanPromptParser.activityPhrases("Starbucks, đánh bida, ăn tối nhà hàng, dạo hồ Gươm"))
                .containsExactly("Starbucks", "đánh bida", "ăn tối nhà hàng", "dạo hồ Gươm");
    }
}
