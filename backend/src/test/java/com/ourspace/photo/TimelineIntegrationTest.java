package com.ourspace.photo;

import com.fasterxml.jackson.databind.JsonNode;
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
import java.util.HashSet;
import java.util.Set;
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
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class TimelineIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired CoupleRepository couples;
    @Autowired CoupleMemberRepository members;
    @Autowired TokenService tokens;
    private String tokenA;
    private String tokenB;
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
        String suffix = UUID.randomUUID().toString();
        User a = users.save(new User("timeline-a-" + suffix + "@example.com", "hash", "Alex"));
        User b = users.save(new User("timeline-b-" + suffix + "@example.com", "hash", "Sam"));
        User c = users.save(new User("timeline-c-" + suffix + "@example.com", "hash", "Charlie"));
        CoupleEntity couple = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        members.save(new CoupleMemberEntity(couple, a, "MEMBER"));
        members.save(new CoupleMemberEntity(couple, b, "MEMBER"));
        tokenA = tokens.issue(a.getId());
        tokenB = tokens.issue(b.getId());
        tokenC = tokens.issue(c.getId());
    }

    @Test void timelinePagesDoNotSkipOrRepeatPhotos() throws Exception {
        Set<String> uploaded = new HashSet<>();
        for (int i = 0; i < 3; i++) uploaded.add(upload(tokenA));

        MvcResult first = mvc.perform(get("/api/v1/photos")
                        .param("limit", "2")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(2))
                .andReturn();
        JsonNode page = json.readTree(first.getResponse().getContentAsString());
        String cursor = page.get("nextCursor").asText();
        assertThat(cursor).isNotBlank();

        MvcResult second = mvc.perform(get("/api/v1/photos")
                        .param("limit", "2")
                        .param("cursor", cursor)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.nextCursor").doesNotExist())
                .andReturn();

        Set<String> seen = new HashSet<>();
        page.get("items").forEach(item -> seen.add(item.get("id").asText()));
        json.readTree(second.getResponse().getContentAsString()).get("items")
                .forEach(item -> seen.add(item.get("id").asText()));
        assertThat(seen).isEqualTo(uploaded);

        mvc.perform(get("/api/v1/photos").param("cursor", "not-a-cursor")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_CURSOR"));
        mvc.perform(get("/api/v1/photos").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("PHOTO_NOT_FOUND"));
    }

    @Test void oneCurrentReactionPerUserAndOutsiderSeesNothing() throws Exception {
        String id = upload(tokenA);
        mvc.perform(get("/api/v1/photos/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.senderDisplayName").value("Alex"))
                .andExpect(jsonPath("$.reactions.length()").value(0))
                .andExpect(jsonPath("$.imagePath").value("/api/v1/photos/" + id + "/image"));

        mvc.perform(put("/api/v1/photos/" + id + "/reaction")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"LOVE\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reactions.length()").value(1))
                .andExpect(jsonPath("$.reactions[0].type").value("LOVE"));
        mvc.perform(put("/api/v1/photos/" + id + "/reaction")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"sad\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reactions.length()").value(1))
                .andExpect(jsonPath("$.reactions[0].type").value("SAD"));
        mvc.perform(put("/api/v1/photos/" + id + "/reaction")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"LIKE\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reactions.length()").value(2));
        mvc.perform(delete("/api/v1/photos/" + id + "/reaction")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reactions.length()").value(1))
                .andExpect(jsonPath("$.reactions[0].userId").exists())
                .andExpect(jsonPath("$.reactions[0].type").value("LIKE"));

        mvc.perform(put("/api/v1/photos/" + id + "/reaction")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"WOW\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_REACTION"));
        mvc.perform(get("/api/v1/photos/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/photos/" + id + "/reaction")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"LIKE\"}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isNotFound());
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
