package com.ourspace.photo;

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
import java.time.LocalDate;
import java.time.ZoneOffset;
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

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class MomentsIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired CoupleRepository couples;
    @Autowired CoupleMemberRepository members;
    @Autowired PhotoRepository photos;
    @Autowired TokenService tokens;
    private String tokenA;
    private String tokenC;
    private static final byte[] PNG = png();

    @BeforeEach void setup() {
        User a = users.save(new User("moments-a@example.com", "hash", "Alex"));
        User b = users.save(new User("moments-b@example.com", "hash", "Sam"));
        User c = users.save(new User("moments-c@example.com", "hash", "Charlie"));
        User d = users.save(new User("moments-d@example.com", "hash", "Dana"));
        CoupleEntity first = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        CoupleEntity second = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        members.save(new CoupleMemberEntity(first, a, "MEMBER"));
        members.save(new CoupleMemberEntity(first, b, "MEMBER"));
        members.save(new CoupleMemberEntity(second, c, "MEMBER"));
        members.save(new CoupleMemberEntity(second, d, "MEMBER"));
        tokenA = tokens.issue(a.getId());
        tokenC = tokens.issue(c.getId());
    }

    @Test void noteIsStoredAndLastYearSameDayIsReturned() throws Exception {
        String id = upload("tan hoc roi");
        mvc.perform(get("/api/v1/photos/latest").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.note").value("tan hoc roi"));
        Photo photo = photos.findById(UUID.fromString(id)).orElseThrow();
        LocalDate today = LocalDate.now(ZoneOffset.ofHours(7));
        photo.setCreatedAt(today.minusYears(1).atTime(10, 0).toInstant(ZoneOffset.ofHours(7)));
        photos.saveAndFlush(photo);
        upload(null);
        mvc.perform(get("/api/v1/photos/on-this-day").param("offsetMinutes", "420")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].id").value(id))
                .andExpect(jsonPath("$.items[0].note").value("tan hoc roi"));
        mvc.perform(multipart("/api/v1/photos")
                        .file(new MockMultipartFile("file", "photo.png", "image/png", PNG))
                        .param("note", "x".repeat(81))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA)
                        .header("Idempotency-Key", UUID.randomUUID()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PHOTO_NOTE"));
    }

    @Test void sealedMessageHidesBodyUntilOpenDate() throws Exception {
        String tomorrow = LocalDate.now(ZoneOffset.ofHours(7)).plusDays(1).toString();
        String id = json.readTree(mvc.perform(post("/api/v1/sealed-messages")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"body\":\"Mo vao ngay mai\",\"openOn\":\"" + tomorrow + "\",\"offsetMinutes\":420}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.sealed").value(true))
                .andExpect(jsonPath("$.body").doesNotExist())
                .andReturn().getResponse().getContentAsString()).get("id").asText();
        mvc.perform(get("/api/v1/sealed-messages").param("offsetMinutes", "420")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].id").value(id))
                .andExpect(jsonPath("$.items[0].body").doesNotExist())
                .andExpect(jsonPath("$.items[0].hasPhoto").value(false));
        mvc.perform(get("/api/v1/sealed-messages").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenC))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(post("/api/v1/sealed-messages")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"body\":\"hom nay\",\"openOn\":\"" + LocalDate.now(ZoneOffset.ofHours(7)) + "\",\"offsetMinutes\":420}")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_CAPSULE"));
    }

    private String upload(String note) throws Exception {
        var request = multipart("/api/v1/photos")
                .file(new MockMultipartFile("file", "photo.png", "image/png", PNG))
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA)
                .header("Idempotency-Key", UUID.randomUUID());
        if (note != null) request.param("note", note);
        return json.readTree(mvc.perform(request).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString()).get("id").asText();
    }

    private static byte[] png() {
        try {
            var output = new ByteArrayOutputStream();
            ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output);
            return output.toByteArray();
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }
}
