package mx.edu.utez.sruu.favorite;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;

/** Alta/baja idempotente de favoritos (HU-32). */
@Service
public class FavoriteService {

    private final FavoriteRepository favorites;
    private final ListingRepository listings;
    private final UserRepository users;
    private final Clock clock;

    public FavoriteService(
            FavoriteRepository favorites,
            ListingRepository listings,
            UserRepository users,
            Clock clock) {
        this.favorites = favorites;
        this.listings = listings;
        this.users = users;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<UUID> list(UUID userId) {
        return favorites.findByUser(userId).stream().map(Favorite::getListingId).toList();
    }

    @Transactional
    public void add(UUID userId, UUID listingId) {
        if (favorites.findOne(userId, listingId).isPresent()) return;
        final User user = users.findById(userId).orElseThrow(() ->
                new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_INVALID", "La sesión ya no es válida."));
        final Listing listing = listings.findById(listingId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND", "No existe esa publicación."));
        favorites.save(Favorite.of(user, listing, clock.instant()));
    }

    @Transactional
    public void remove(UUID userId, UUID listingId) {
        favorites.findOne(userId, listingId).ifPresent(favorites::delete);
    }
}
