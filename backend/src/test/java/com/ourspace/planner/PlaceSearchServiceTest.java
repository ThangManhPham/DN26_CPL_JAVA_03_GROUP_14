package com.ourspace.planner;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

class PlaceSearchServiceTest {
    @Test void nearestNamedRestaurantsAreKept() throws Exception {
        String body = """
                {"elements":[
                  {"type":"node","id":1,"lat":16.47,"lon":107.58,"tags":{"name":"Cơm hến","amenity":"restaurant","addr:street":"Nguyễn Sinh Cung","cuisine":"vietnamese"}},
                  {"type":"way","id":2,"center":{"lat":16.90,"lon":107.90},"tags":{"name":"Xa","amenity":"cafe"}},
                  {"type":"node","id":3,"lat":16.463,"lon":107.590,"tags":{"name":"","amenity":"restaurant"}}
                ]}
                """;
        var places = PlaceSearchService.parseOverpass(new ObjectMapper().readTree(body), 16.463, 107.590);
        assertThat(places).extracting(PlaceSearchService.Place::name).containsExactly("Cơm hến", "Xa");
        assertThat(places.get(0).kind()).isEqualTo("Quán ăn");
        assertThat(places.get(0).address()).contains("Nguyễn Sinh Cung");
        assertThat(places.get(0).mapUrl()).isEqualTo("https://www.openstreetmap.org/node/1");
        assertThat(places.get(0).reviewNote()).contains("không có điểm review");
    }

    @Test void todoTextPicksMatchingPlaceType() {
        assertThat(PlaceSearchService.intentFor("Đánh bida với người ấy").key()).isEqualTo("bida");
        assertThat(PlaceSearchService.intentFor("Ăn tối nhà hàng").key()).isEqualTo("restaurant");
        assertThat(PlaceSearchService.intentFor("Uống cà phê").key()).isEqualTo("cafe");
        assertThat(PlaceSearchService.intentFor("Xem phim").key()).isEqualTo("cinema");
        assertThat(PlaceSearchService.intentFor("chơi cầu lông").key()).isEqualTo("badminton");
        assertThat(PlaceSearchService.intentFor("cầu lông").queries()).containsExactly("badminton", "sân cầu lông");
        assertThat(PlaceSearchService.intentForTyped("cầu lông").queries()).containsExactly("badminton", "sân cầu lông");
        assertThat(PlaceSearchService.intentFor("cầu lông").queries()).doesNotContain("cầu lông");
        assertThat(PlaceSearchService.intentFor(null).key()).isEqualTo("food");
    }

    @Test void knownCitiesResolveWithoutNominatim() {
        assertThat(PlaceSearchService.cityCenter("Đà Nẵng")).containsExactly(16.0471, 108.2062);
        assertThat(PlaceSearchService.cityCenter("Ha Noi")).containsExactly(21.0285, 105.8542);
        assertThat(PlaceSearchService.cityCenter("TP.HCM")).containsExactly(10.7769, 106.7009);
        assertThat(PlaceSearchService.cityCenter("Khánh Hoà")).containsExactly(12.2388, 109.1967);
        assertThat(PlaceSearchService.cityCenter("Khanh Hoa")).containsExactly(12.2388, 109.1967);
    }

    @Test void bidaSearchUsesBilliardsThenBida() {
        assertThat(PlaceSearchService.intentFor("bida").queries()).containsExactly("billiards", "bida");
        assertThat(PlaceSearchService.intentFor("Uống cà phê").queries()).containsExactly("cafe");
    }

    @Test void eatingTodoSearchesTheDishNotTheWordRestaurant() {
        assertThat(PlaceSearchService.stripVerbs("ăn bánh mì")).isEqualTo("bánh mì");
        assertThat(PlaceSearchService.intentFor("Ăn bánh mì").queries()).contains("bánh mì", "banh mi");
        assertThat(PlaceSearchService.intentFor("Ăn bánh mì").key()).isEqualTo("todo");
        assertThat(PlaceSearchService.intentFor("ăn tối nhà hàng").key()).isEqualTo("restaurant");
    }

    @Test void namedClubDoesNotCollapseToGenericBidaWhenTypedInSearchBox() {
        assertThat(PlaceSearchService.intentFor("Club 86 Cầu Giấy").key()).isEqualTo("todo");
        assertThat(PlaceSearchService.intentFor("Club 86 Cầu Giấy").queries()).contains("Club 86 Cầu Giấy".toLowerCase());
    }

    @Test void starbuckTypoMapsToStarbucksNotGenericCafe() {
        assertThat(PlaceSearchService.intentForTyped("Cà phê Starbuck").queries()).containsExactly("Starbucks");
        assertThat(PlaceSearchService.intentFor("Cà phê Starbuck").queries()).contains("Starbucks");
        assertThat(PlaceSearchService.intentForTyped("Starbuck").queries()).containsExactly("Starbucks");
        assertThat(PlaceSearchService.intentForTyped("Cà phê").key()).isEqualTo("cafe");
    }
}
