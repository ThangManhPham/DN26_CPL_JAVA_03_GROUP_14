package com.ourspace.ai;

import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** Local drafts only. Uses data the couple already stored and never calls an outside model. */
public final class LocalDrafts {
    private static final ZoneOffset ZONE = ZoneOffset.ofHours(7);
    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("d/M/yyyy").withZone(ZONE);

    private LocalDrafts() {}

    public record Moment(Instant createdAt, String note) {}

    public static String memory(String albumTitle, List<Moment> moments, String extraNotes) {
        StringBuilder text = new StringBuilder();
        int count = moments.size();
        text.append("Trong album \"").append(albumTitle).append("\" hai bạn đang giữ ")
                .append(count).append(count == 1 ? " tấm ảnh." : " tấm ảnh.");
        List<Moment> captioned = new ArrayList<>();
        for (Moment moment : moments) {
            if (moment.note() != null && !moment.note().isBlank()) captioned.add(moment);
        }
        if (captioned.isEmpty()) {
            text.append(" Chưa tấm nào có ghi chú, nên bản nháp chỉ bám theo ngày chụp.");
        } else {
            int shown = Math.min(4, captioned.size());
            for (int i = 0; i < shown; i++) {
                Moment moment = captioned.get(i);
                text.append(i == 0 ? " " : " ");
                text.append("Tấm ngày ").append(DAY.format(moment.createdAt()))
                        .append(" còn dòng \"").append(moment.note().trim()).append("\".");
            }
            if (captioned.size() > shown) {
                text.append(" Còn ").append(captioned.size() - shown).append(" dòng ghi chú khác trong album.");
            }
        }
        if (count >= 2) {
            text.append(" Các ảnh chạy từ ").append(DAY.format(moments.get(0).createdAt()))
                    .append(" đến ").append(DAY.format(moments.get(count - 1).createdAt())).append(".");
        } else if (count == 1) {
            text.append(" Ảnh được giữ vào ").append(DAY.format(moments.get(0).createdAt())).append(".");
        }
        if (extraNotes != null && !extraNotes.isBlank()) {
            text.append(" Hai bạn muốn kể thêm: ").append(extraNotes.trim()).append(".");
        }
        text.append(" Sửa lại cho đúng ký ức của hai bạn. App không thêm sự kiện ngoài ảnh và ghi chú đã có.");
        return clip(text.toString(), 4000);
    }

    public record PlaceStop(String name, String address) {}

    public static String datePlan(String city, int budget, String currency, int durationMinutes, String interests, String notes) {
        return datePlan(city, budget, currency, durationMinutes, interests, notes, java.util.List.of());
    }

    public static String datePlan(String city, int budget, String currency, int durationMinutes, String interests,
                                  String notes, java.util.List<PlaceStop> places) {
        List<String> tags = tags(interests);
        int stops = durationMinutes <= 90 ? 2 : durationMinutes <= 240 ? 3 : 4;
        int baseMinutes = durationMinutes / stops;
        int extraMinutes = durationMinutes % stops;
        int baseMoney = budget / stops;
        int extraMoney = budget % stops;
        StringBuilder text = new StringBuilder();
        text.append(stops).append(" chặng ở ").append(city).append(", khoảng ")
                .append(hours(durationMinutes)).append(", chia tầm ").append(money(budget, currency)).append(".\n");
        for (int i = 0; i < stops; i++) {
            int minutes = baseMinutes + (i == stops - 1 ? extraMinutes : 0);
            int slice = baseMoney + (i == stops - 1 ? extraMoney : 0);
            String tag = tags.get(i % tags.size());
            text.append(i + 1).append(". ").append(minutes).append(" phút · ")
                    .append(money(slice, currency)).append(" — ").append(activity(tag)).append("\n");
        }
        if (places != null && !places.isEmpty()) {
            text.append("Quán đã chọn trên bản đồ:\n");
            for (PlaceStop place : places) {
                if (place.name() == null || place.name().isBlank()) continue;
                text.append("- ").append(place.name().trim());
                if (place.address() != null && !place.address().isBlank()) {
                    text.append(" — ").append(place.address().trim());
                }
                text.append("\n");
            }
        }
        if (notes != null && !notes.isBlank()) {
            text.append("Hai bạn dặn thêm: ").append(notes.trim()).append(".\n");
        }
        text.append("Nếu một chặng không hợp, đổi chặng kế bên. Quán trên bản đồ là vị trí thật, không có điểm review, và app không đặt chỗ.");
        return clip(text.toString().trim(), 2000);
    }

    private static List<String> tags(String interests) {
        String[] parts = interests.split("[,;/]|\\s+và\\s+");
        List<String> tags = new ArrayList<>();
        for (String part : parts) {
            String clean = part.trim();
            if (!clean.isEmpty()) tags.add(clean);
        }
        if (tags.isEmpty()) tags.add(interests.trim());
        return tags;
    }

    private static String activity(String interest) {
        String text = interest.toLowerCase(Locale.ROOT);
        if (has(text, "cà phê", "cafe", "coffee")) return "ngồi một quán cà phê, gọi một món vừa túi tiền";
        if (has(text, "ăn", "phở", "bún", "cơm", "food")) return "chọn một bữa gần đó, không cần quán nổi tiếng";
        if (has(text, "đi bộ", "dạo", "walk")) return "đi bộ một vòng và dừng chỗ nào hai bạn thấy thích";
        if (has(text, "phim", "movie", "chiếu")) return "xem một suất vừa giờ, tính vé vào phần tiền của chặng này";
        if (has(text, "biển", "hồ", "sông")) return "ra gần nước, ngồi một lúc, không hứa chỗ nào còn đẹp";
        if (has(text, "sách", "đọc", "book")) return "tìm một chỗ yên để đọc hoặc kể cho nhau một đoạn";
        if (has(text, "nhạc", "music")) return "nghe nhạc chung, ở quán hoặc bằng tai nghe";
        if (has(text, "bảo tàng", "triển lãm", "museum")) return "xem một chỗ trưng bày, kiểm tra giá vé trước khi vào";
        if (has(text, "công viên", "cây", "park")) return "ngồi một khoảng mát, mang nước nếu ngân sách đang chặt";
        if (has(text, "mua", "shop")) return "đi dạo xem đồ và chỉ giữ một món nhỏ trong số tiền chặng này";
        return "dành chặng này cho \"" + interest.trim() + "\", chọn chỗ gần để còn giờ";
    }

    private static boolean has(String text, String... needles) {
        for (String needle : needles) {
            if (text.contains(needle)) return true;
        }
        return false;
    }

    private static String hours(int minutes) {
        int hour = minutes / 60;
        int rest = minutes % 60;
        if (hour == 0) return rest + " phút";
        if (rest == 0) return hour + " giờ";
        return hour + " giờ " + rest + " phút";
    }

    private static String money(int amount, String currency) {
        if (!"VND".equals(currency)) return amount + " " + currency;
        String digits = Integer.toString(Math.max(amount, 0));
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < digits.length(); i++) {
            if (i > 0 && (digits.length() - i) % 3 == 0) out.append('.');
            out.append(digits.charAt(i));
        }
        return out.append("đ").toString();
    }

    private static String clip(String value, int max) {
        if (value.length() <= max) return value;
        return value.substring(0, max);
    }
}
