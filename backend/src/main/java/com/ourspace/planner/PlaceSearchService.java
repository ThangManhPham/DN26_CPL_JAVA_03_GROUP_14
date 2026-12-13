package com.ourspace.planner;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.ourspace.common.exception.ApiException;
import com.ourspace.pairing.service.ActiveCoupleAccess;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.text.Normalizer;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class PlaceSearchService {
    static final String REVIEW_NOTE = "Bản đồ mở không có điểm review. Ghim chỉ là vị trí thật của quán.";
    private static final String USER_AGENT = "OurSpaceCoursework/1.0 (educational couple app)";
    private static final Set<String> SKIP_CATEGORIES = Set.of("place", "highway", "boundary", "railway", "waterway");
    private static final Set<String> KEEP_CATEGORIES = Set.of("amenity", "shop", "leisure", "tourism", "craft", "sport", "club");
    private static final Set<String> WEAK_NEEDS = Set.of("toi", "sang", "trua", "chieu", "dem", "nhe", "di", "nhau", "voi", "ay");
    /** ~20 km around the city center. Smaller boxes miss districts; `q=restaurant Hà Nội` matches restaurants named Hà Nội abroad. */
    private static final double VIEWBOX_DEG = 0.18;
    /** Demo cities skip Nominatim geocoding (the slow first hop). */
    static final Map<String, double[]> CITY_CENTERS = Map.ofEntries(
            entry("ha noi", 21.0285, 105.8542),
            entry("hanoi", 21.0285, 105.8542),
            entry("hn", 21.0285, 105.8542),
            entry("da nang", 16.0471, 108.2062),
            entry("danang", 16.0471, 108.2062),
            entry("ho chi minh", 10.7769, 106.7009),
            entry("ho chi minh city", 10.7769, 106.7009),
            entry("hcm", 10.7769, 106.7009),
            entry("tphcm", 10.7769, 106.7009),
            entry("sai gon", 10.7769, 106.7009),
            entry("saigon", 10.7769, 106.7009),
            entry("hue", 16.4637, 107.5909),
            entry("hai phong", 20.8449, 106.6881),
            entry("can tho", 10.0452, 105.7469),
            entry("nha trang", 12.2388, 109.1967),
            entry("khanh hoa", 12.2388, 109.1967),
            entry("khanh hoa province", 12.2388, 109.1967),
            entry("da lat", 11.9404, 108.4583),
            entry("vung tau", 10.3460, 107.0843),
            entry("quy nhon", 13.7820, 109.2196),
            entry("ha long", 20.9500, 107.0800),
            entry("bien hoa", 10.9574, 106.8426));
    private final ActiveCoupleAccess couples;
    private final ObjectMapper json;
    private final HttpClient http;
    private final Map<String, Cached> cache = new ConcurrentHashMap<>();
    private final Map<String, double[]> geocodedCities = new ConcurrentHashMap<>();

    private static Map.Entry<String, double[]> entry(String key, double lat, double lon) {
        return Map.entry(key, new double[] {lat, lon});
    }

    public PlaceSearchService(ActiveCoupleAccess couples, ObjectMapper json) {
        this.couples = couples;
        this.json = json;
        this.http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(6)).build();
    }

    public PlacePage search(UUID userId, String city) {
        return search(userId, city, null, null);
    }

    public PlacePage search(UUID userId, String city, String need) {
        return search(userId, city, need, null);
    }

    public PlacePage search(UUID userId, String city, String need, String q) {
        couples.require(userId);
        String query = city == null ? "" : city.trim();
        if (query.isEmpty() || query.length() > 80) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLACE_QUERY", "Enter a city name.");
        }
        String typed = q == null ? "" : q.trim();
        if (typed.length() > 80) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PLACE_QUERY", "Enter a shorter place name.");
        }
        PlaceIntent intent = typed.isEmpty() ? intentFor(need) : intentForTyped(typed);
        String key = fold(query) + "|" + intent.key() + "|" + fold(String.join(" ", intent.queries()));
        Cached cached = cache.get(key);
        if (cached != null && cached.expiresAt > System.currentTimeMillis()) return cached.page;
        try {
            double[] center = resolveCity(query);
            double lat = center[0];
            double lon = center[1];
            List<Place> found = lookupPlaces(lat, lon, intent, query);
            found.sort(Comparator.comparingDouble(Place::metersAway));
            List<Place> items = found.size() > 12 ? List.copyOf(found.subList(0, 12)) : List.copyOf(found);
            PlacePage page = new PlacePage(lat, lon, "OpenStreetMap", items, intent.key(), intent.label());
            if (!items.isEmpty()) {
                if (cache.size() > 32) cache.clear();
                cache.put(key, new Cached(page, System.currentTimeMillis() + Duration.ofMinutes(10).toMillis()));
            }
            return page;
        } catch (ApiException error) {
            throw error;
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PLACE_LOOKUP_FAILED", "Map lookup was interrupted.");
        } catch (IOException error) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PLACE_LOOKUP_FAILED", "Map lookup is unavailable.");
        }
    }

    /** Search-box text: keep the brand/name, do not collapse “cà phê Starbuck” to generic cafe. */
    static PlaceIntent intentForTyped(String typed) {
        String text = typed == null ? "" : typed.trim();
        if (text.isEmpty()) return intentFor(null);
        PlaceIntent brand = brandIntent(fold(text));
        if (brand != null) return brand;
        String leftover = stripCategoryPrefix(text);
        if (!leftover.isBlank() && !fold(leftover).equals(fold(text))) {
            PlaceIntent leftoverBrand = brandIntent(fold(leftover));
            if (leftoverBrand != null) return leftoverBrand;
            if (!weakNeed(leftover)) {
                String ascii = fold(leftover);
                if (!ascii.equals(leftover) && !ascii.isBlank()) {
                    return intent("search", leftover, leftover, ascii);
                }
                return intent("search", leftover, leftover);
            }
        }
        if (!weakNeed(text) && !genericCategory(fold(text))) {
            String ascii = fold(text);
            if (!ascii.equals(text.toLowerCase(Locale.ROOT)) && !ascii.isBlank()) {
                return intent("search", text, text, ascii);
            }
            return intent("search", text, text);
        }
        return intentFor(text);
    }

    static PlaceIntent brandIntent(String folded) {
        if (folded.contains("starbuck")) return intent("search", "Starbucks", "Starbucks");
        if (folded.contains("highland")) return intent("search", "Highlands", "Highlands Coffee", "Highlands");
        if (folded.contains("phuc long")) return intent("search", "Phúc Long", "Phuc Long");
        if (folded.contains("cong ca phe") || folded.contains("cong caphe")) {
            return intent("search", "Cộng Cà Phê", "Cong Caphe", "Cộng");
        }
        if (folded.contains("coffee house")) return intent("search", "The Coffee House", "The Coffee House");
        if (folded.contains("trung nguyen")) return intent("search", "Trung Nguyên", "Trung Nguyen");
        if (folded.contains("mixue")) return intent("search", "Mixue", "Mixue");
        return null;
    }

    static String stripCategoryPrefix(String text) {
        return text.toLowerCase(Locale.ROOT).trim()
                .replaceFirst("^(cà phê|ca phe|quán cà phê|cafe|coffee|nhà hàng|nha hang|quán|quan|tiệm|tiem)\\s+", "")
                .trim();
    }

    static boolean genericCategory(String folded) {
        return Set.of(
                "ca phe", "cafe", "coffee", "quan", "nha hang", "restaurant", "bida", "billiards",
                "cau long", "san cau long", "badminton", "tennis", "bong ro", "basketball", "gym", "phong gym"
        ).contains(folded);
    }

    /** Map to-do text (bida, nhà hàng, cà phê…) to OSM search terms. */
    static PlaceIntent intentFor(String need) {
        String text = need == null ? "" : need.toLowerCase(Locale.ROOT);
        PlaceIntent brand = brandIntent(fold(text));
        if (brand != null) return brand;
        if (has(text, "bida", "billiard", "billard", "pool")) {
            return intent("bida", "Quán bida", "billiards", "bida");
        }
        if (has(text, "karaoke")) {
            return intent("karaoke", "Karaoke", "karaoke");
        }
        if (has(text, "bowling")) {
            return intent("bowling", "Bowling", "bowling");
        }
        if (has(text, "cầu lông", "cau long", "badminton")) {
            // Never query bare "cầu lông": Nominatim matches Cầu Long Biên (the bridge).
            return intent("badminton", "Sân cầu lông", "badminton", "sân cầu lông");
        }
        if (has(text, "tennis")) {
            return intent("tennis", "Sân tennis", "tennis");
        }
        if (has(text, "bóng rổ", "bong ro", "basketball")) {
            return intent("basketball", "Sân bóng rổ", "basketball");
        }
        if (has(text, "phòng gym", "phong gym", "gym", "fitness")) {
            return intent("gym", "Phòng gym", "fitness", "gym");
        }
        if (has(text, "phim", "rạp", "chiếu", "cinema", "movie")) {
            return intent("cinema", "Rạp phim", "cinema");
        }
        if (has(text, "cà phê", "ca phe", "cafe", "coffee", "trà sữa", "tra sua")) {
            return intent("cafe", "Cà phê", "cafe");
        }
        if (has(text, "bar", "rượu", "bia", "pub", "cocktail")) {
            return intent("bar", "Quán bar", "bar");
        }
        if (has(text, "bảo tàng", "bao tang", "museum", "triển lãm")) {
            return intent("museum", "Bảo tàng", "museum");
        }
        if (has(text, "công viên", "cong vien", "park", "đi bộ", "di bo", "dạo")) {
            return intent("park", "Công viên", "park");
        }
        if (has(text, "spa", "massage")) {
            return intent("spa", "Spa", "spa");
        }
        if (has(text, "nhà hàng", "nha hang", "restaurant", "dinner", "lunch")) {
            return intent("restaurant", "Nhà hàng", "restaurant");
        }
        String leftover = stripVerbs(text);
        if (!weakNeed(leftover)) {
            String ascii = fold(leftover);
            if (!ascii.equals(leftover) && !ascii.isBlank()) {
                return intent("todo", leftover, leftover, ascii);
            }
            return intent("todo", leftover, leftover);
        }
        if (has(text, "ăn", "cơm", "phở", "bún")) {
            return intent("restaurant", "Nhà hàng", "restaurant");
        }
        return intent("food", "Quán ăn / cà phê", "restaurant", "cafe");
    }

    static String stripVerbs(String text) {
        return text.replaceFirst("^(ăn|uống|đi|chơi|xem|đánh|ghé)\\s+", "").trim();
    }

    static boolean weakNeed(String leftover) {
        String folded = fold(leftover);
        return folded.isBlank() || folded.length() < 3 || WEAK_NEEDS.contains(folded);
    }

    private static PlaceIntent intent(String key, String label, String... queries) {
        return new PlaceIntent(key, label, List.of(queries));
    }

    private static boolean has(String text, String... needles) {
        for (String needle : needles) {
            if (text.contains(needle)) return true;
        }
        return false;
    }

    static List<Place> parseNominatimPlaces(JsonNode restaurants, JsonNode cafes, double centerLat, double centerLon) {
        List<Place> found = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        addNominatim(found, seen, restaurants, "Quán ăn", centerLat, centerLon);
        addNominatim(found, seen, cafes, "Cà phê", centerLat, centerLon);
        found.sort(Comparator.comparingDouble(Place::metersAway));
        return found.size() > 8 ? List.copyOf(found.subList(0, 8)) : List.copyOf(found);
    }

    private static void addNominatim(List<Place> found, java.util.Set<String> seen, JsonNode array, String kind,
                                     double centerLat, double centerLon) {
        if (!array.isArray()) return;
        for (JsonNode item : array) {
            String name = item.path("name").asText("");
            if (name.isBlank()) {
                String display = item.path("display_name").asText("");
                name = display.contains(",") ? display.substring(0, display.indexOf(',')) : display;
            }
            if (name.isBlank()) continue;
            String category = item.path("category").asText("");
            if (SKIP_CATEGORIES.contains(category)) continue;
            if (!category.isBlank() && !KEEP_CATEGORIES.contains(category)) continue;
            String id = item.path("osm_type").asText("node") + "/" + item.path("osm_id").asText("");
            if (!seen.add(id)) continue;
            double lat = item.path("lat").asDouble();
            double lon = item.path("lon").asDouble();
            found.add(new Place(id, name.trim(), kind, lat, lon, null, blankToNull(item.path("display_name").asText("")),
                    null, "https://www.openstreetmap.org/" + id, REVIEW_NOTE, distance(centerLat, centerLon, lat, lon)));
        }
    }

    static List<Place> parseOverpass(JsonNode root, double centerLat, double centerLon) {
        return parseOverpass(root, centerLat, centerLon, "Quán ăn");
    }

    static List<Place> parseOverpass(JsonNode root, double centerLat, double centerLon, String defaultKind) {
        List<Place> found = new ArrayList<>();
        for (JsonNode element : root.path("elements")) {
            JsonNode tags = element.path("tags");
            String name = tags.path("name").asText("");
            if (name.isBlank()) continue;
            double lat = element.has("lat") ? element.path("lat").asDouble() : element.path("center").path("lat").asDouble();
            double lon = element.has("lon") ? element.path("lon").asDouble() : element.path("center").path("lon").asDouble();
            if (lat == 0 && lon == 0) continue;
            String type = element.path("type").asText("node");
            long id = element.path("id").asLong();
            found.add(new Place(
                    type + "/" + id,
                    name.trim(),
                    kindFromTags(tags, defaultKind),
                    lat,
                    lon,
                    blankToNull(tags.path("cuisine").asText("")),
                    address(tags),
                    blankToNull(tags.path("opening_hours").asText("")),
                    "https://www.openstreetmap.org/" + type + "/" + id,
                    REVIEW_NOTE,
                    distance(centerLat, centerLon, lat, lon)));
        }
        found.sort(Comparator.comparingDouble(Place::metersAway));
        return found.size() > 8 ? List.copyOf(found.subList(0, 8)) : List.copyOf(found);
    }

    private List<Place> lookupPlaces(double lat, double lon, PlaceIntent intent, String city)
            throws IOException, InterruptedException {
        List<Place> found = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        boolean first = true;
        for (String term : intent.queries()) {
            if (!first) Thread.sleep(1100);
            first = false;
            addNominatim(found, seen, json.readTree(get(nominatimNearby(term, lat, lon))), intent.label(), lat, lon);
            if (found.isEmpty()) {
                Thread.sleep(1100);
                addNominatim(found, seen, json.readTree(get(nominatim(term + " " + city))), intent.label(), lat, lon);
            }
            String cityFold = fold(city);
            found.removeIf(place -> place.metersAway() > 25_000 || fold(place.name()).equals(cityFold));
            if (found.size() >= 6) break;
        }
        return found;
    }

    private double[] resolveCity(String query) throws IOException, InterruptedException {
        double[] known = cityCenter(query);
        if (known != null) return known;
        String folded = fold(query);
        double[] cached = geocodedCities.get(folded);
        if (cached != null) return cached;
        JsonNode located = json.readTree(get(nominatim(query)));
        if (!located.isArray() || located.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "PLACE_NOT_FOUND", "No map match for that city.");
        }
        double[] center = {located.get(0).path("lat").asDouble(), located.get(0).path("lon").asDouble()};
        geocodedCities.put(folded, center);
        return center;
    }

    static double[] cityCenter(String query) {
        String folded = fold(query);
        double[] exact = CITY_CENTERS.get(folded);
        if (exact != null) return exact;
        String stripped = folded.replace("thanh pho ", "").replace("tp ", "").trim();
        return CITY_CENTERS.get(stripped);
    }

    static String fold(String raw) {
        String nfd = Normalizer.normalize(raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT), Normalizer.Form.NFD);
        return nfd.replaceAll("\\p{M}+", "").replace('đ', 'd').replaceAll("[^a-z0-9]+", " ").trim();
    }

    static String kindFromTags(JsonNode tags, String fallback) {
        String amenity = tags.path("amenity").asText("");
        String leisure = tags.path("leisure").asText("");
        String tourism = tags.path("tourism").asText("");
        String sport = tags.path("sport").asText("");
        String name = tags.path("name").asText("").toLowerCase(Locale.ROOT);
        if ("billiards".equals(amenity) || "billiards".equals(leisure) || "billiards".equals(sport)
                || name.contains("bida")) {
            return "Quán bida";
        }
        if ("badminton".equals(sport) || name.contains("cầu lông") || name.contains("badminton")) {
            return "Sân cầu lông";
        }
        if ("tennis".equals(sport) || name.contains("tennis")) return "Sân tennis";
        if ("basketball".equals(sport) || name.contains("bóng rổ")) return "Sân bóng rổ";
        if ("fitness_centre".equals(leisure) || "gym".equals(leisure) || name.contains("gym")) return "Phòng gym";
        if ("karaoke_box".equals(amenity) || "karaoke".equals(leisure) || name.contains("karaoke")) return "Karaoke";
        if ("bowling_alley".equals(leisure)) return "Bowling";
        if ("museum".equals(tourism)) return "Bảo tàng";
        if ("park".equals(leisure)) return "Công viên";
        if (!amenity.isBlank()) return kindLabel(amenity);
        return fallback == null || fallback.isBlank() ? "Quán ăn" : fallback;
    }

    private String get(URI uri) throws IOException, InterruptedException {
        return send(HttpRequest.newBuilder(uri)
                .timeout(Duration.ofSeconds(8))
                .header("User-Agent", USER_AGENT)
                .header("Accept", "application/json")
                .GET()
                .build());
    }

    private String send(HttpRequest request) throws IOException, InterruptedException {
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() >= 400) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PLACE_LOOKUP_FAILED", "Map lookup is unavailable.");
        }
        String body = response.body() == null ? "" : response.body().stripLeading();
        if (!(body.startsWith("{") || body.startsWith("["))) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "PLACE_LOOKUP_FAILED", "Map lookup is unavailable.");
        }
        return response.body();
    }

    private static URI nominatimNearby(String term, double lat, double lon) {
        String viewbox = (lon - VIEWBOX_DEG) + "," + (lat + VIEWBOX_DEG) + ","
                + (lon + VIEWBOX_DEG) + "," + (lat - VIEWBOX_DEG);
        return URI.create("https://nominatim.openstreetmap.org/search?format=jsonv2&limit=15&bounded=1&q="
                + URLEncoder.encode(term, StandardCharsets.UTF_8)
                + "&viewbox=" + URLEncoder.encode(viewbox, StandardCharsets.UTF_8));
    }

    private static URI nominatim(String city) {
        return URI.create("https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q="
                + URLEncoder.encode(city, StandardCharsets.UTF_8));
    }

    private static String address(JsonNode tags) {
        String street = tags.path("addr:street").asText("");
        String number = tags.path("addr:housenumber").asText("");
        String city = tags.path("addr:city").asText("");
        String line = (number + " " + street).trim();
        if (!city.isBlank()) line = line.isBlank() ? city : line + ", " + city;
        return blankToNull(line);
    }

    private static String kindLabel(String amenity) {
        return switch (amenity) {
            case "cafe" -> "Cà phê";
            case "fast_food" -> "Đồ ăn nhanh";
            case "billiards" -> "Quán bida";
            case "cinema" -> "Rạp phim";
            case "bar", "pub" -> "Quán bar";
            case "karaoke_box", "karaoke" -> "Karaoke";
            case "cinema_theatre" -> "Rạp phim";
            default -> "Quán ăn";
        };
    }

    private static String blankToNull(String value) {
        String clean = value == null ? "" : value.trim();
        return clean.isEmpty() ? null : clean;
    }

    private static double distance(double lat1, double lon1, double lat2, double lon2) {
        double dLat = Math.toRadians(lat2 - lat1);
        double dLon = Math.toRadians(lon2 - lon1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
        return 6_371_000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    }

    private record Cached(PlacePage page, long expiresAt) {}

    public record Place(String id, String name, String kind, double lat, double lon, String cuisine, String address,
                        String openingHours, String mapUrl, String reviewNote, double metersAway) {}

    record PlaceIntent(String key, String label, List<String> queries) {}

    public record PlacePage(double centerLat, double centerLon, String source, List<Place> items,
                            String intent, String intentLabel) {
        public PlacePage(double centerLat, double centerLon, String source, List<Place> items) {
            this(centerLat, centerLon, source, items, "food", "Quán ăn / cà phê");
        }
    }
}
