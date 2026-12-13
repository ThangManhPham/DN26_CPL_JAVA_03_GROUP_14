package com.ourspace.ai;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

class DatePlanAiClientTest {
    private final ObjectMapper json = new ObjectMapper();

    @Test void parseContentReadsFencedJsonAndSteps() throws Exception {
        String content = """
                ```json
                {"title":"Buổi hẹn Huế","summary":"Đi cà phê rồi dạo sông.","steps":[
                  {"date":"2026-12-14","time":"18:00","task":"Cà phê","placeName":"Cơm hến"},
                  {"date":"2026-12-14","time":"19:30","task":"Đi bộ"}
                ]}
                ```
                """;
        DatePlanAiClient.Draft draft = DatePlanAiClient.parseContent(content, json);
        assertThat(draft.title()).isEqualTo("Buổi hẹn Huế");
        assertThat(draft.summary()).contains("cà phê");
        assertThat(draft.steps()).hasSize(2);
        assertThat(draft.steps().getFirst().task()).isEqualTo("Cà phê");
        assertThat(draft.steps().getFirst().placeName()).isEqualTo("Cơm hến");
        assertThat(draft.steps().getFirst().lat()).isNull();
    }

    @Test void blankKeyDisablesRemoteCalls() {
        DatePlanAiClient client = new DatePlanAiClient(json, "  ", "", "gemini-2.0-flash", 10);
        assertThat(client.enabled()).isFalse();
        assertThat(client.draft("Huế", 120, 0, "cà phê", null, java.util.List.of())).isEmpty();
    }

    @Test void retiredGemini20IsReplacedBeforeCalling() {
        assertThat(DatePlanAiClient.resolvedModel("gemini-2.0-flash")).isEqualTo("gemini-3.8-flash");
        assertThat(DatePlanAiClient.modelsToTry("gemini-2.0-flash"))
                .startsWith("gemini-3.8-flash")
                .doesNotContain("gemini-2.0-flash");
    }
}
