package com.ourspace.identity.service;

import com.ourspace.common.exception.ApiException;
import com.ourspace.identity.dto.*;
import com.ourspace.identity.entity.User;
import com.ourspace.identity.repository.UserRepository;
import com.ourspace.pairing.repository.CoupleMemberRepository;
import com.ourspace.pairing.repository.CoupleRepository;
import com.ourspace.photo.PhotoStorage;
import com.ourspace.security.TokenService;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class IdentityService {
    private static final long MAX_AVATAR_BYTES = 10 * 1024 * 1024;
    private final UserRepository users;
    private final PasswordEncoder passwords;
    private final TokenService tokens;
    private final PhotoStorage storage;
    private final CoupleRepository couples;
    private final CoupleMemberRepository members;
    private final String dummyHash;

    public IdentityService(UserRepository users, PasswordEncoder passwords, TokenService tokens,
                           PhotoStorage storage, CoupleRepository couples, CoupleMemberRepository members) {
        this.users = users; this.passwords = passwords; this.tokens = tokens;
        this.storage = storage; this.couples = couples; this.members = members;
        // Perform the same BCrypt check for unknown email to reduce account enumeration via timing.
        this.dummyHash = passwords.encode(UUID.randomUUID().toString());
    }

    public record AvatarImage(byte[] bytes, String mimeType) {}

    public UserResponse register(RegisterRequest request) {
        var user = new User(request.email(), passwords.encode(request.password()), request.displayName().strip());
        try { return users.saveAndFlush(user).toResponse(); }
        catch (DataIntegrityViolationException ex) {
            // The repository transaction has rolled back before this lookup.
            // Do not misreport unrelated integrity/database errors as duplicate emails.
            if (users.findByEmail(request.email()).isPresent())
                throw new ApiException(HttpStatus.CONFLICT, "EMAIL_ALREADY_EXISTS", "Email is already registered.");
            throw ex;
        }
    }

    @Transactional(readOnly = true)
    public LoginResponse login(LoginRequest request) {
        var user = users.findByEmail(request.email());
        boolean matches = passwords.matches(request.password(), user.map(User::getPasswordHash).orElse(dummyHash));
        if (!matches || user.isEmpty())
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Email or password is incorrect.");
        return new LoginResponse(tokens.issue(user.get().getId()), "Bearer", user.get().toResponse());
    }

    @Transactional(readOnly = true)
    public UserResponse profile(UUID userId) { return requireUser(userId).toResponse(); }

    @Transactional
    public UserResponse update(UUID userId, UpdateProfileRequest request) {
        var user = requireUser(userId);
        if (request.getDisplayName() != null) user.setDisplayName(request.getDisplayName().strip());
        if (request.isAvatarKeyPresent()) {
            var key = request.getAvatarKey();
            if (key != null && (!key.startsWith("avatars/" + userId + "/") ||
                    key.contains("..") || !key.matches("[a-zA-Z0-9/_-]+\\.[a-zA-Z0-9]+")))
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "VALIDATION_ERROR",
                        "Avatar key must reference your own avatars/{userId}/ namespace.");
            user.setAvatarKey(key);
        }
        return user.toResponse();
    }

    @Transactional
    public UserResponse uploadAvatar(UUID userId, MultipartFile file) {
        var user = requireUser(userId);
        if (file == null || file.isEmpty() || file.getSize() > MAX_AVATAR_BYTES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PHOTO_SIZE", "Photo must be between 1 byte and 10 MB.");
        }
        String mime = normalizeMime(file.getContentType());
        if (!"image/jpeg".equals(mime) && !"image/png".equals(mime)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PHOTO_TYPE", "Only JPEG and PNG photos are supported.");
        }
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PHOTO_TYPE", "Photo content is invalid.");
        }
        if (bytes.length != file.getSize() || bytes.length > MAX_AVATAR_BYTES || !validSignature(mime, bytes)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PHOTO_TYPE", "Photo content does not match its format.");
        }
        validateDecodedImage(bytes, mime);
        String key = "avatars/" + userId + "/avatar." + ("image/png".equals(mime) ? "png" : "jpg");
        storage.put(key, bytes, mime);
        try {
            String previous = user.getAvatarKey();
            user.setAvatarKey(key);
            if (previous != null && !previous.equals(key)) deleteQuietly(previous);
            return user.toResponse();
        } catch (RuntimeException ex) {
            deleteQuietly(key);
            throw ex;
        }
    }

    @Transactional
    public UserResponse clearAvatar(UUID userId) {
        var user = requireUser(userId);
        String previous = user.getAvatarKey();
        user.setAvatarKey(null);
        if (previous != null && previous.startsWith("avatars/" + userId + "/")) deleteQuietly(previous);
        return user.toResponse();
    }

    @Transactional(readOnly = true)
    public AvatarImage readAvatar(UUID viewerId, UUID ownerId) {
        if (!viewerId.equals(ownerId) && !sharesActiveCouple(viewerId, ownerId)) {
            throw avatarMissing();
        }
        var owner = users.findById(ownerId).orElseThrow(IdentityService::avatarMissing);
        String key = owner.getAvatarKey();
        if (key == null || !key.startsWith("avatars/" + ownerId + "/") || key.contains("..")) throw avatarMissing();
        byte[] bytes;
        try {
            bytes = storage.get(key);
        } catch (RuntimeException ex) {
            throw avatarMissing();
        }
        if (bytes == null || bytes.length == 0) throw avatarMissing();
        String mime = key.endsWith(".png") ? "image/png" : "image/jpeg";
        return new AvatarImage(bytes, mime);
    }

    private boolean sharesActiveCouple(UUID viewerId, UUID ownerId) {
        var couple = couples.findActiveCoupleByUserId(viewerId);
        if (couple.isEmpty()) return false;
        return members.findByIdCoupleIdAndLeftAtIsNull(couple.get().getId()).stream()
                .anyMatch(member -> ownerId.equals(member.getUser().getId()));
    }

    private static ApiException avatarMissing() {
        return new ApiException(HttpStatus.NOT_FOUND, "AVATAR_NOT_FOUND", "No avatar found.");
    }

    private static String normalizeMime(String mime) {
        if (mime == null) return "";
        int separator = mime.indexOf(';');
        return (separator < 0 ? mime : mime.substring(0, separator)).trim().toLowerCase();
    }

    private static boolean validSignature(String mime, byte[] bytes) {
        if ("image/jpeg".equals(mime)) {
            return bytes.length >= 3 && (bytes[0] & 255) == 255 && (bytes[1] & 255) == 216 && (bytes[2] & 255) == 255;
        }
        return bytes.length >= 8 && (bytes[0] & 255) == 137 && bytes[1] == 80 && bytes[2] == 78 && bytes[3] == 71
                && bytes[4] == 13 && bytes[5] == 10 && bytes[6] == 26 && bytes[7] == 10;
    }

    private static void validateDecodedImage(byte[] bytes, String mime) {
        try (var stream = ImageIO.createImageInputStream(new ByteArrayInputStream(bytes))) {
            var readers = ImageIO.getImageReaders(stream);
            if (!readers.hasNext()) throw new IOException("No image decoder");
            var reader = readers.next();
            try {
                reader.setInput(stream);
                String format = reader.getFormatName();
                if (!("image/png".equals(mime) && "png".equalsIgnoreCase(format)) &&
                    !("image/jpeg".equals(mime) && "jpeg".equalsIgnoreCase(format))) {
                    throw new IOException("Format mismatch");
                }
                long pixels = (long) reader.getWidth(0) * reader.getHeight(0);
                BufferedImage image = reader.read(0);
                if (pixels < 1 || pixels > 16_000_000 || image == null) {
                    throw new IOException("Invalid dimensions or image data");
                }
            } finally {
                reader.dispose();
            }
        } catch (IOException | RuntimeException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PHOTO_TYPE", "Photo content is invalid.");
        }
    }

    private void deleteQuietly(String key) {
        try { storage.delete(key); } catch (RuntimeException ignored) { }
    }

    private User requireUser(UUID id) {
        return users.findById(id).orElseThrow(() -> new ApiException(
                HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Account is no longer available."));
    }
}
