package com.rdp.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.rdp.dto.ApiDtos.ListingDraftView;
import com.rdp.entity.DonationCategory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

import java.util.Map;

@Service
public class ListingDraftService {
    private final RestClient client = RestClient.create();
    private final ObjectMapper mapper;
    private final String apiKey;
    private final String model;

    public ListingDraftService(ObjectMapper mapper,
            @Value("${app.gemini.api-key:}") String apiKey,
            @Value("${app.gemini.model:gemini-3.5-flash-lite}") String model) {
        this.mapper = mapper;
        this.apiKey = apiKey;
        this.model = model;
    }

    public ListingDraftView generate(String donorDescription) {
        if (apiKey.isBlank()) throw new IllegalStateException("Gemini is not configured.");
        String prompt = "You write useful, trustworthy donation listings for a community sharing app. " +
                "Turn the donor's rough notes into a polished listing, not a lightly edited copy. " +
                "Return JSON only with keys title, category, description, quantity. " +
                "Title is the most important field: rewrite it as a short marketplace-style headline of 3-6 words. " +
                "Lead with the actual item name, add only one useful distinguishing detail, use title case, " +
                "and never make it a sentence, generic label, or a copy of the donor notes. " +
                "Examples: 'Three Kids Winter Coats' becomes 'Kids Winter Coats'; " +
                "'I have some old books to give' becomes 'Used Books for Sharing'. " +
                "Write a helpful 2-sentence description: sentence 1 clearly explains what is being offered; " +
                "sentence 2 explains its practical use or who it could help, based only on obvious item purpose. " +
                "Rewrite fragments into complete natural sentences and avoid repeating the title verbatim. " +
                "Never invent brand, condition, size, location, completeness, or quality. " +
                "Do not include a count in the title; put counts only in quantity. " +
                "category must be exactly one of FOOD, CLOTHING, ELECTRONICS, BOOKS, FURNITURE, TOYS, HOUSEHOLD, OTHER. " +
                "quantity must be the stated number of individual items when present; otherwise 1. " +
                "Donor notes: " + donorDescription;
        try {
            JsonNode response = client.post()
                    .uri("https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent", model)
                    .header("x-goog-api-key", apiKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("contents", new Object[]{Map.of("parts", new Object[]{Map.of("text", prompt)})},
                            "generationConfig", Map.of("responseMimeType", "application/json")))
                    .retrieve().body(JsonNode.class);
            String text = response.path("candidates").path(0).path("content").path("parts").path(0).path("text").asText();
            JsonNode draft = mapper.readTree(text);
            DonationCategory category = category(draft.path("category").asText("OTHER"));
            int quantity = Math.max(1, Math.min(10000, draft.path("quantity").asInt(1)));
            return new ListingDraftView(draft.path("title").asText("Donated item"), category,
                    draft.path("description").asText(donorDescription), quantity);
        } catch (Exception ex) {
            throw new IllegalStateException("Could not generate listing suggestions. Please try again or fill the form manually.", ex);
        }
    }

    private DonationCategory category(String value) {
        String normalized = value.toUpperCase().replaceAll("[^A-Z]", "");
        if (normalized.contains("APPAREL") || normalized.contains("CLOTH")) return DonationCategory.CLOTHING;
        if (normalized.contains("GROCERY") || normalized.contains("FOOD")) return DonationCategory.FOOD;
        if (normalized.contains("ELECTRONIC") || normalized.contains("COMPUTER")) return DonationCategory.ELECTRONICS;
        if (normalized.contains("BOOK")) return DonationCategory.BOOKS;
        if (normalized.contains("FURNITURE")) return DonationCategory.FURNITURE;
        if (normalized.contains("TOY")) return DonationCategory.TOYS;
        if (normalized.contains("HOUSEHOLD")) return DonationCategory.HOUSEHOLD;
        try { return DonationCategory.valueOf(normalized); }
        catch (IllegalArgumentException ignored) { return DonationCategory.OTHER; }
    }
}
