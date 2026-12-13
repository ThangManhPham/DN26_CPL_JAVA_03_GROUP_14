package com.ourspace.album;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.ourspace.identity.entity.User;
import com.ourspace.identity.repository.UserRepository;
import com.ourspace.pairing.entity.CoupleEntity;
import com.ourspace.pairing.entity.CoupleMemberEntity;
import com.ourspace.pairing.entity.CoupleStatus;
import com.ourspace.pairing.repository.CoupleMemberRepository;
import com.ourspace.pairing.repository.CoupleRepository;
import com.ourspace.security.TokenService;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class AlbumAndPlanIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired CoupleRepository couples;
    @Autowired CoupleMemberRepository members;
    @Autowired MemoryStoryRepository stories;
    @Autowired TokenService tokens;
    private String tokenA;
    private String tokenC;
    private static final byte[] PNG = makePng();

    private static byte[] makePng() {
        try {
            var output = new ByteArrayOutputStream();
            ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output);
            return output.toByteArray();
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    @BeforeEach void setup() {
        User a = users.save(new User("album-a@example.com", "hash", "Alex"));
        User b = users.save(new User("album-b@example.com", "hash", "Sam"));
        User c = users.save(new User("album-c@example.com", "hash", "Charlie"));
        User d = users.save(new User("album-d@example.com", "hash", "Dana"));
        CoupleEntity first = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        CoupleEntity second = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        members.save(new CoupleMemberEntity(first, a, "MEMBER"));
        members.save(new CoupleMemberEntity(first, b, "MEMBER"));
        members.save(new CoupleMemberEntity(second, c, "MEMBER"));
        members.save(new CoupleMemberEntity(second, d, "MEMBER"));
        tokenA = tokens.issue(a.getId());
        tokenC = tokens.issue(c.getId());
    }

    @Test void albumKeepsOnlySameCouplePhotosAndStoryNeedsConsent() throws Exception {
        String photoId = upload(tokenA);
        String albumId = json.readTree(mvc.perform(post("/api/v1/albums")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Cuối tuần\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString()).get("id").asText();

        mvc.perform(put("/api/v1/albums/" + albumId + "/photos/" + photoId)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.photos.length()").value(1));
        mvc.perform(put("/api/v1/albums/" + albumId + "/photos/" + photoId)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/albums/" + albumId).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());

        long before = stories.count();
        mvc.perform(post("/api/v1/ai/memory-stories")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"albumId\":\"" + albumId + "\",\"selectedPhotoIds\":[\"" + photoId + "\"],\"consent\":false}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("CONSENT_REQUIRED"));
        assertThat(stories.count()).isEqualTo(before);

        String storyId = json.readTree(mvc.perform(post("/api/v1/ai/memory-stories")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"albumId\":\"" + albumId + "\",\"selectedPhotoIds\":[\"" + photoId + "\"],\"notes\":\"biển\",\"consent\":true}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.storyText").value(org.hamcrest.Matchers.containsString("biển")))
                .andReturn().getResponse().getContentAsString()).get("id").asText();
        mvc.perform(patch("/api/v1/ai/memory-stories/" + storyId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"storyText\":\"Hai bạn ở biển.\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.storyText").value("Hai bạn ở biển."));
        mvc.perform(delete("/api/v1/albums/" + albumId + "/photos/" + photoId)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.photos.length()").value(0));
    }

    @Test void manualPlanCanBeEditedAndAiDraftIsUnverified() throws Exception {
        String created = mvc.perform(post("/api/v1/date-plans")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Cà phê\",\"city\":\"Đà Lạt\",\"budgetAmount\":200000,\"currency\":\"VND\",\"durationMinutes\":90,\"interests\":\"đi bộ\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("MANUAL"))
                .andExpect(jsonPath("$.verified").value(false))
                .andExpect(jsonPath("$.version").value(0))
                .andReturn().getResponse().getContentAsString();
        String planId = json.readTree(created).get("id").asText();
        mvc.perform(patch("/api/v1/date-plans/" + planId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Cà phê sửa\",\"city\":\"Đà Lạt\",\"budgetAmount\":250000,\"currency\":\"vnd\",\"durationMinutes\":120,\"interests\":\"đi bộ\",\"version\":0}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Cà phê sửa"))
                .andExpect(jsonPath("$.budgetAmount").value(250000))
                .andExpect(jsonPath("$.version").value(1));
        mvc.perform(patch("/api/v1/date-plans/" + planId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Bản cũ\",\"city\":\"Đà Lạt\",\"budgetAmount\":250000,\"currency\":\"VND\",\"durationMinutes\":120,\"interests\":\"đi bộ\",\"version\":0}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("PLAN_CONFLICT"));
        mvc.perform(get("/api/v1/date-plans/" + planId).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());
        String event = mvc.perform(post("/api/v1/date-plans/" + planId + "/calendar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.title").value("Cà phê sửa"))
                .andReturn().getResponse().getContentAsString();
        String eventId = json.readTree(event).get("id").asText();
        mvc.perform(get("/api/v1/date-plans/" + planId).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.calendarEventId").value(eventId));
        mvc.perform(get("/api/v1/events/" + eventId).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Cà phê sửa"));
        mvc.perform(post("/api/v1/date-plans/" + planId + "/calendar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(eventId));
        mvc.perform(post("/api/v1/date-plans/" + planId + "/calendar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());

        mvc.perform(post("/api/v1/ai/date-plans")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"city\":\"Huế\",\"budgetAmount\":300000,\"durationMinutes\":180,\"interests\":\"ăn\",\"consent\":false}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("CONSENT_REQUIRED"));
        mvc.perform(post("/api/v1/ai/date-plans")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"city\":\"Huế\",\"budgetAmount\":300000,\"durationMinutes\":180,\"interests\":\"ăn\",\"consent\":true}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.verified").value(false))
                .andExpect(jsonPath("$.disclaimer").exists())
                .andExpect(jsonPath("$.suggestion").value(org.hamcrest.Matchers.containsString("Huế")))
                .andExpect(jsonPath("$.suggestion").value(org.hamcrest.Matchers.containsString("1.")));
    }

    private String upload(String token) throws Exception {
        return json.readTree(mvc.perform(multipart("/api/v1/photos")
                        .file(new MockMultipartFile("file", "photo.png", "image/png", PNG))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .header("Idempotency-Key", UUID.randomUUID()))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString()).get("id").asText();
    }
}
