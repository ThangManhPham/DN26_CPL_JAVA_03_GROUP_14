package com.ourspace.identity;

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
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class AvatarIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired UserRepository users;
    @Autowired CoupleRepository couples;
    @Autowired CoupleMemberRepository members;
    @Autowired TokenService tokens;
    private User an;
    private User binh;
    private String tokenAn;
    private String tokenBinh;
    private String tokenChi;
    private static final byte[] PNG = png();

    private static byte[] png() {
        try {
            var output = new ByteArrayOutputStream();
            ImageIO.write(new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output);
            return output.toByteArray();
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    @BeforeEach void setup() {
        an = users.save(new User("avatar-an@example.com", "hash", "An"));
        binh = users.save(new User("avatar-binh@example.com", "hash", "Binh"));
        User chi = users.save(new User("avatar-chi@example.com", "hash", "Chi"));
        CoupleEntity couple = couples.save(new CoupleEntity(UUID.randomUUID(), CoupleStatus.ACTIVE));
        members.save(new CoupleMemberEntity(couple, an, "MEMBER"));
        members.save(new CoupleMemberEntity(couple, binh, "MEMBER"));
        tokenAn = tokens.issue(an.getId());
        tokenBinh = tokens.issue(binh.getId());
        tokenChi = tokens.issue(chi.getId());
    }

    @Test void ownerAndPartnerCanReadAvatarButOutsiderCannot() throws Exception {
        String key = "avatars/" + an.getId() + "/avatar.png";
        mvc.perform(multipart("/api/v1/users/me/avatar")
                        .file(new MockMultipartFile("file", "avatar.png", "image/png", PNG))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.avatarKey").value(key))
                .andExpect(jsonPath("$.passwordHash").doesNotExist());
        mvc.perform(get("/api/v1/users/" + an.getId() + "/avatar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isOk())
                .andExpect(header().string(HttpHeaders.CACHE_CONTROL, "private, no-store"))
                .andExpect(content().contentType("image/png"))
                .andExpect(content().bytes(PNG));
        mvc.perform(get("/api/v1/users/" + an.getId() + "/avatar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenBinh))
                .andExpect(status().isOk())
                .andExpect(content().bytes(PNG));
        mvc.perform(get("/api/v1/couples/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenBinh))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.members[?(@.id == '" + an.getId() + "')].hasAvatar").value(true));
        mvc.perform(get("/api/v1/users/" + an.getId() + "/avatar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenChi))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("AVATAR_NOT_FOUND"));
        mvc.perform(get("/api/v1/users/" + an.getId() + "/avatar"))
                .andExpect(status().isUnauthorized());
    }

    @Test void invalidBytesDoNotSetAvatarAndClearRemovesIt() throws Exception {
        mvc.perform(multipart("/api/v1/users/me/avatar")
                        .file(new MockMultipartFile("file", "avatar.png", "image/png", "not-an-image".getBytes()))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PHOTO_TYPE"));
        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.avatarKey").value(nullValue()));
        mvc.perform(multipart("/api/v1/users/me/avatar")
                        .file(new MockMultipartFile("file", "avatar.png", "image/png", PNG))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isOk());
        mvc.perform(delete("/api/v1/users/me/avatar").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenAn))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.avatarKey").value(nullValue()));
        mvc.perform(get("/api/v1/users/" + an.getId() + "/avatar")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenBinh))
                .andExpect(status().isNotFound());
    }
}
