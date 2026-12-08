package com.ourspace.album;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface AlbumPhotoRepository extends JpaRepository<AlbumPhoto, AlbumPhotoId> {
    List<AlbumPhoto> findByIdAlbumIdOrderByAddedAtAsc(UUID albumId);

    @Query("SELECT ap.id.albumId, COUNT(ap) FROM AlbumPhoto ap WHERE ap.id.albumId IN :ids GROUP BY ap.id.albumId")
    List<Object[]> countByAlbumIds(Collection<UUID> ids);

    void deleteByIdAlbumIdAndIdPhotoId(UUID albumId, UUID photoId);
}
