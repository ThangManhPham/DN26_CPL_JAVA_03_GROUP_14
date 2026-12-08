package com.ourspace.photo;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.util.List;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record PhotoPageResponse(List<TimelinePhotoResponse> items, String nextCursor) {}
