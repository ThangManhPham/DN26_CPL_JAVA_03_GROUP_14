package com.ourspace.planner;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Đọc ngân sách và số ngày/giờ từ câu mô tả tự do (ô sở thích). */
public final class PlanPromptParser {
    private static final Pattern MILLION = Pattern.compile("(\\d+(?:[.,]\\d+)?)\\s*triệu");
    private static final Pattern THOUSAND = Pattern.compile("(\\d+(?:[.,]\\d+)?)\\s*(?:k|nghìn|nghin)\\b");
    private static final Pattern VND = Pattern.compile("(\\d{1,3}(?:[.\\s]\\d{3})+|\\d{4,9})\\s*(?:vnd|đồng|dong|đ)\\b");
    private static final Pattern DAYS = Pattern.compile("(\\d{1,2})\\s*ngày");
    private static final Pattern HOURS = Pattern.compile("(\\d{1,2})\\s*(?:tiếng|giờ|gio)\\b");
    private static final Pattern MINUTES = Pattern.compile("(\\d{2,4})\\s*phút");

    public record Hint(Integer budgetVnd, Integer durationMinutes) {}

    private PlanPromptParser() {}

    public static Hint parse(String raw) {
        String text = raw == null ? "" : raw.toLowerCase(Locale.ROOT).replace('đ', 'd');
        return new Hint(firstBudget(text), firstDuration(text));
    }

    /** Việc thật (Starbucks, bida…) — bỏ cụm tiền/số ngày. */
    public static List<String> activityPhrases(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        String[] parts = raw.split("[,;/]|\\s+và\\s+");
        List<String> phrases = new ArrayList<>();
        for (String part : parts) {
            String clean = part.trim();
            if (clean.isEmpty() || isBudgetOrDurationOnly(clean)) continue;
            phrases.add(clean);
        }
        return phrases;
    }

    static boolean isBudgetOrDurationOnly(String part) {
        Hint hint = parse(part);
        if (hint.budgetVnd() == null && hint.durationMinutes() == null) return false;
        String leftover = part.toLowerCase(Locale.ROOT)
                .replaceAll("\\d+(?:[.,]\\d+)?", " ")
                .replaceAll("triệu|vnd|đồng|dong|nghìn|nghin|ngày|tiếng|giờ|gio|phút|rảnh|khoảng|\\bk\\b", " ")
                .replaceAll("[^\\p{L}]+", " ")
                .trim();
        return leftover.isBlank() || leftover.length() < 3;
    }

    private static Integer firstBudget(String text) {
        Matcher million = MILLION.matcher(text);
        if (million.find()) {
            return clampBudget(Math.round(number(million.group(1)) * 1_000_000f));
        }
        Matcher thousand = THOUSAND.matcher(text);
        if (thousand.find()) {
            return clampBudget(Math.round(number(thousand.group(1)) * 1_000f));
        }
        Matcher vnd = VND.matcher(text);
        if (vnd.find()) {
            return clampBudget(Math.round(number(vnd.group(1).replaceAll("[.\\s]", ""))));
        }
        return null;
    }

    private static Integer firstDuration(String text) {
        Matcher days = DAYS.matcher(text);
        if (days.find()) {
            return clampDuration(Integer.parseInt(days.group(1)) * 1_440);
        }
        Matcher hours = HOURS.matcher(text);
        if (hours.find()) {
            return clampDuration(Integer.parseInt(hours.group(1)) * 60);
        }
        Matcher minutes = MINUTES.matcher(text);
        if (minutes.find()) {
            return clampDuration(Integer.parseInt(minutes.group(1)));
        }
        return null;
    }

    private static float number(String raw) {
        return Float.parseFloat(raw.replace(',', '.').replace(" ", ""));
    }

    private static int clampBudget(float value) {
        if (value < 0) return 0;
        if (value > 100_000_000) return 100_000_000;
        return Math.round(value);
    }

    private static int clampDuration(int minutes) {
        if (minutes < 30) return 30;
        if (minutes > 10_080) return 10_080;
        return minutes;
    }
}
