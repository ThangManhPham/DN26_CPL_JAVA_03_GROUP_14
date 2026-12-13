package com.ourspace.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.ourspace.planner.DatePlanService.ChosenPlace;
import com.ourspace.planner.DatePlanService.PlanStep;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Gọi model theo OpenAI Chat Completions (Gemini/Groq/OpenAI).
 * Không log prompt. Không gửi toạ độ. Key chỉ lấy từ env.
 */
@Component
public class DatePlanAiClient {
    private static final Logger log = LoggerFactory.getLogger(DatePlanAiClient.class);
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private final ObjectMapper json;
    private final HttpClient http;
    private final String apiKey;
    private final String baseUrl;
    private final String model;
    private final Duration timeout;

    public DatePlanAiClient(
            ObjectMapper json,
            @Value("${ourspace.ai.api-key:}") String apiKey,
            @Value("${ourspace.ai.base-url:https://generativelanguage.googleapis.com/v1beta/openai}") String baseUrl,
            @Value("${ourspace.ai.model:gemini-3.8-flash}") String model,
            @Value("${ourspace.ai.timeout-seconds:20}") int timeoutSeconds) {
        this.json = json;
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.baseUrl = trimSlash(baseUrl == null || baseUrl.isBlank()
                ? "https://generativelanguage.googleapis.com/v1beta/openai"
                : baseUrl.trim());
        this.model = resolvedModel(model);
        this.timeout = Duration.ofSeconds(Math.max(5, timeoutSeconds));
        this.http = HttpClient.newBuilder().connectTimeout(this.timeout).build();
    }

    public boolean enabled() {
        return !apiKey.isBlank();
    }

    public Optional<Draft> draft(String city, int durationMinutes, int budgetAmount, String interests, String notes,
                                 List<ChosenPlace> places) {
        if (!enabled()) return Optional.empty();
        for (String candidate : modelsToTry()) {
            try {
                Optional<Draft> draft = call(candidate, city, durationMinutes, budgetAmount, interests, notes, places);
                if (draft.isPresent()) return draft;
            } catch (InterruptedException error) {
                Thread.currentThread().interrupt();
                log.warn("Date-plan AI call interrupted");
                return Optional.empty();
            } catch (Exception error) {
                log.warn("Date-plan AI {} failed: {}", candidate, error.getClass().getSimpleName());
            }
        }
        return Optional.empty();
    }

    static String resolvedModel(String configured) {
        String name = configured == null ? "" : configured.trim();
        if (name.isBlank() || retired(name)) return "gemini-3.8-flash";
        return name;
    }

    private List<String> modelsToTry() {
        return modelsToTry(model);
    }

    static List<String> modelsToTry(String configured) {
        List<String> models = new ArrayList<>();
        String preferred = resolvedModel(configured);
        models.add(preferred);
        for (String fallback : List.of("gemini-3.8-flash", "gemini-2.5-flash", "gemini-3.5-flash-lite")) {
            if (!retired(fallback) && !models.contains(fallback)) models.add(fallback);
        }
        return models;
    }

    private static boolean retired(String name) {
        String folded = name == null ? "" : name.trim().toLowerCase();
        folded = folded.startsWith("models/") ? folded.substring("models/".length()) : folded;
        return folded.equals("gemini-2.0-flash") || folded.equals("gemini-2.0-flash-001");
    }

    private Optional<Draft> call(String candidate, String city, int durationMinutes, int budgetAmount, String interests,
                                 String notes, List<ChosenPlace> places) throws Exception {
        String body = json.writeValueAsString(
                chatBody(candidate, city, durationMinutes, budgetAmount, interests, notes, places));
        HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl + "/chat/completions"))
                .timeout(timeout)
                .header("Authorization", "Bearer " + apiKey)
                .header("Content-Type", "application/json")
                .header("User-Agent", "OurSpaceCoursework/1.0")
                .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            log.warn("Date-plan AI {} returned {}: {}", candidate, response.statusCode(),
                    snippet(response.body()));
            return Optional.empty();
        }
        JsonNode root = json.readTree(response.body());
        String content = root.path("choices").path(0).path("message").path("content").asText("");
        return Optional.of(parseContent(content, json));
    }

    private static String snippet(String body) {
        String text = body == null ? "" : body.replaceAll("\\s+", " ").trim();
        return text.length() <= 180 ? text : text.substring(0, 180);
    }

    static Draft parseContent(String content, ObjectMapper json) throws Exception {
        JsonNode root = json.readTree(extractJson(content));
        String title = text(root, "title");
        String summary = text(root, "summary");
        if (summary.isBlank()) summary = text(root, "suggestion");
        if (summary.isBlank()) {
            throw new IllegalArgumentException("empty summary");
        }
        List<PlanStep> steps = new ArrayList<>();
        JsonNode items = root.path("steps");
        if (items.isArray()) {
            String today = LocalDate.now(ZONE).toString();
            for (JsonNode item : items) {
                if (!item.isObject()) continue;
                String task = text(item, "task");
                if (task.isBlank()) continue;
                String date = text(item, "date");
                if (!date.matches("\\d{4}-\\d{2}-\\d{2}")) date = today;
                String time = text(item, "time");
                if (time.matches("^\\d:[0-5]\\d$")) time = "0" + time;
                if (time.isBlank() || !time.matches("^([01]\\d|2[0-3]):[0-5]\\d$")) time = "18:00";
                String placeName = emptyToNull(text(item, "placeName"));
                String address = emptyToNull(text(item, "address"));
                steps.add(new PlanStep(UUID.randomUUID().toString(), date, time, task, placeName, address,
                        null, null, false));
                if (steps.size() == 36) break;
            }
        }
        return new Draft(title.isBlank() ? null : title, summary, List.copyOf(steps));
    }

    private Map<String, Object> chatBody(String candidate, String city, int durationMinutes, int budgetAmount,
                                         String interests, String notes, List<ChosenPlace> places) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", candidate);
        body.put("temperature", 0.6);
        List<Map<String, String>> messages = new ArrayList<>();
        messages.add(Map.of("role", "system", "content", systemPrompt()));
        messages.add(Map.of("role", "user", "content",
                userPrompt(city, durationMinutes, budgetAmount, interests, notes, places)));
        body.put("messages", messages);
        return body;
    }

    private static String systemPrompt() {
        return """
                Bạn lập kế hoạch hẹn hò bằng tiếng Việt cho một cặp đôi.
                Chỉ trả JSON hợp lệ, không markdown, schema:
                {"title":"...","summary":"...","steps":[{"date":"YYYY-MM-DD","time":"HH:mm","task":"...","placeName":null,"address":null}]}
                summary là đoạn gợi ý có thể đọc, tối đa 1200 ký tự.
                steps 2–12 việc. Nếu thời lượng từ 1 ngày trở lên, chia theo từng ngày (date khác nhau), 3–6 việc/ngày.
                Tôn trọng ngân sách tổng, không bịa giá vé/giá món chính xác.
                Nếu user nêu quán hoặc chỗ cụ thể (Starbucks, bida, hồ Gươm…), biến thành bước to-do (task + placeName).
                Không bịa địa chỉ, giờ mở cửa, điểm review, hay khẳng định đã đặt chỗ. Backend sẽ gắn quán OSM.
                """;
    }

    private static String userPrompt(String city, int durationMinutes, int budgetAmount, String interests, String notes,
                                     List<ChosenPlace> places) {
        StringBuilder text = new StringBuilder();
        text.append("Thành phố: ").append(city).append('\n');
        text.append("Ngân sách khoảng: ").append(Math.max(budgetAmount, 0)).append(" VND\n");
        text.append("Thời lượng: ").append(describeDuration(durationMinutes))
                .append(" (").append(durationMinutes).append(" phút)\n");
        text.append("Mô tả của cặp đôi: ").append(interests == null || interests.isBlank() ? "(chưa ghi)" : interests)
                .append('\n');
        if (notes != null && !notes.isBlank()) {
            text.append("Ghi chú: ").append(notes.trim()).append('\n');
        }
        if (places != null && !places.isEmpty()) {
            text.append("Quán user đã chọn (ưu tiên dùng tên này, không thêm địa chỉ bịa):\n");
            int count = 0;
            for (ChosenPlace place : places) {
                if (place == null || place.name() == null || place.name().isBlank()) continue;
                text.append("- ").append(place.name().trim());
                if (place.address() != null && !place.address().isBlank()) {
                    text.append(" / ").append(place.address().trim());
                }
                text.append('\n');
                if (++count == 5) break;
            }
        }
        text.append("Hôm nay (Asia/Ho_Chi_Minh): ").append(LocalDate.now(ZONE)).append('\n');
        return text.toString();
    }

    private static String describeDuration(int minutes) {
        if (minutes >= 1_440 && minutes % 1_440 == 0) {
            int days = minutes / 1_440;
            return days + (days == 1 ? " ngày" : " ngày");
        }
        if (minutes >= 60 && minutes % 60 == 0) return (minutes / 60) + " giờ";
        return minutes + " phút";
    }

    static String extractJson(String content) {
        String text = content == null ? "" : content.trim();
        if (text.startsWith("```")) {
            int start = text.indexOf('{');
            int end = text.lastIndexOf('}');
            if (start >= 0 && end > start) return text.substring(start, end + 1);
        }
        int start = text.indexOf('{');
        int end = text.lastIndexOf('}');
        if (start >= 0 && end > start) return text.substring(start, end + 1);
        return text;
    }

    private static String text(JsonNode node, String field) {
        JsonNode value = node.path(field);
        return value.isMissingNode() || value.isNull() ? "" : value.asText("").trim();
    }

    private static String emptyToNull(String value) {
        return value == null || value.isBlank() ? null : value;
    }

    private static String trimSlash(String url) {
        return url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
    }

    public record Draft(String title, String summary, List<PlanStep> steps) {}
}
