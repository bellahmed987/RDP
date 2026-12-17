package com.rdp.mapper;

import com.rdp.dto.ApiDtos.*;
import com.rdp.entity.*;
import org.springframework.stereotype.Component;
import java.util.List;
import java.util.ArrayList;

@Component
public class ApiMapper {
    public UserView user(AppUser u) {
        return new UserView(u.getId(), u.getName(), u.getUsername(), u.getUsername() == null ? u.getEmail() : null, u.getPhone(), u.getProfileImageUrl(),
                u.getAddress(), u.getCity(), u.getLatitude(), u.getLongitude(), u.getRole(), u.getStatus(),
                new ArrayList<>(u.getPreferredCategories()), u.getCreatedAt());
    }
    public DonationView donation(Donation d, Double distanceKm, boolean favorite) {
        AppUser donor = d.getDonor();
        return new DonationView(d.getId(), donor.getId(), donor.getName(), donor.getPhone(), donor.getCity(),
                d.getTitle(), d.getCategory(), d.getDescription(), d.getCondition(), d.getQuantity(),
                d.getAvailableQuantity(), d.getPickupAddress(), d.getCity(), d.getLatitude(), d.getLongitude(),
                d.getAvailableFrom(), d.getAvailableUntil(), d.getStatus(), List.copyOf(d.getImageUrls()),
                d.getCreatedAt(), distanceKm, favorite);
    }
    public RequestView request(DonationRequest r) {
        return new RequestView(r.getId(), r.getDonation().getId(), r.getDonation().getTitle(),
                r.getDonation().getDonor().getId(), r.getDonation().getDonor().getName(),
                r.getRecipient().getId(), r.getRecipient().getName(), r.getDonation().getPickupAddress(),
                r.getDonation().getLatitude(), r.getDonation().getLongitude(), r.getQuantity(), r.getMessage(),
                List.copyOf(r.getDonation().getImageUrls()),
                r.getStatus(), r.getCreatedAt(), r.getUpdatedAt(), false, false);
    }
    public RequestView request(DonationRequest r, boolean donorReviewed, boolean recipientReviewed) {
        RequestView base = request(r);
        return new RequestView(base.id(), base.donationId(), base.donationTitle(), base.donorId(), base.donorName(),
                base.recipientId(), base.recipientName(), base.pickupAddress(), base.pickupLatitude(),
                base.pickupLongitude(), base.quantity(), base.message(), base.donationImageUrls(), base.status(),
                base.createdAt(), base.updatedAt(), donorReviewed, recipientReviewed);
    }
    public RatingView rating(Rating r) {
        return new RatingView(r.getId(), r.getRequest().getDonation().getId(), r.getRequest().getDonation().getTitle(),
                r.getDonor().getId(), r.getDonor().getName(), r.getRecipient().getId(), r.getRecipient().getName(),
                r.getReviewer().getId(), r.getReviewer().getName(), r.getTarget().getId(), r.getTarget().getName(),
                r.getScore(), r.getReview(), r.getCreatedAt());
    }
    public MessageView message(ChatMessage m) {
        return new MessageView(m.getId(), m.getConversation().getId(), m.getSender().getId(),
                m.getSender().getName(), m.getBody(), m.getEditedAt() != null,
                m.getDeletedAt() != null,
                m.getKind() == null ? MessageKind.TEXT : m.getKind(),
                m.getAttachmentUrl(), m.getLatitude(), m.getLongitude(), m.getReadAt(), m.getCreatedAt());
    }
    public NotificationView notification(AppNotification n) {
        return new NotificationView(n.getId(), n.getType(), n.getTitle(), n.getBody(),
                n.getReferenceId(), n.isRead(), n.getCreatedAt());
    }
    public ReportView report(UserReport r) {
        return new ReportView(r.getId(), r.getReporter().getId(), r.getReporter().getName(),
                r.getReportedUser() == null ? null : r.getReportedUser().getId(),
                r.getReportedUser() == null ? null : r.getReportedUser().getName(),
                r.getReportedUser() == null ? null : r.getReportedUser().getRole(),
                r.getReportedUser() == null ? null : r.getReportedUser().getStatus(),
                r.getDonation() == null ? null : r.getDonation().getId(),
                r.getDonation() == null ? null : r.getDonation().getTitle(),
                r.getConversation() == null ? null : r.getConversation().getId(),
                r.getReason(), r.getDetails(), r.getStatus(), r.getCreatedAt());
    }
}
