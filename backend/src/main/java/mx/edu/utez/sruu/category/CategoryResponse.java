package mx.edu.utez.sruu.category;

import java.util.UUID;

import mx.edu.utez.sruu.category.CategoryService.CategoryCount;

public record CategoryResponse(
        UUID id,
        String name,
        String slug,
        String description,
        boolean active,
        long count) {

    static CategoryResponse of(Category category) {
        return new CategoryResponse(
                category.getId(), category.getName(), category.getSlug(),
                category.getDescription(), category.isActive(), 0);
    }

    static CategoryResponse of(CategoryCount count) {
        return new CategoryResponse(
                count.id(), count.name(), count.slug(), count.description(),
                count.active(), count.count());
    }
}
