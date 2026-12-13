package com.ourspace.planner;

import com.ourspace.security.SecurityUtils;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.security.core.Authentication;

@RestController
@RequestMapping("/api/v1/places")
public class PlaceController {
    private final PlaceSearchService places;

    public PlaceController(PlaceSearchService places) { this.places = places; }

    @GetMapping
    public PlaceSearchService.PlacePage search(Authentication auth,
                                               @RequestParam String city,
                                               @RequestParam(required = false) String need,
                                               @RequestParam(required = false) String q) {
        return places.search(SecurityUtils.resolveUserId(auth), city, need, q);
    }
}
