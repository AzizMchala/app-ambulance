package com.urgences.api.appointment;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.Year;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.appointment.domain.AppointmentModificationRequest;
import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.appointment.domain.Hospital;
import com.urgences.api.appointment.domain.HospitalBlockedSlot;
import com.urgences.api.appointment.domain.ModificationStatus;
import com.urgences.api.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.BlockSlotRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.BlockedSlotResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateModificationRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalScheduleRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalStatisticsResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.ModificationResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.MonthlyCount;
import com.urgences.api.appointment.dto.AppointmentDtos.ReviewModificationRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.TimeSlotResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.VerifyQrResponse;
import com.urgences.api.common.ApiException;
import com.urgences.api.common.PageResponse;
import com.urgences.api.notification.NotificationService;
import com.urgences.api.notification.domain.NotificationType;
import com.urgences.api.user.UserRepository;

@Service
public class AppointmentService {

    private static final List<AppointmentStatus> TERMINAL_STATUSES = List.of(
        AppointmentStatus.CANCELLED, AppointmentStatus.REJECTED, AppointmentStatus.COMPLETED
    );

    private static final List<String> ALL_SLOTS = List.of(
        "08:30 - 09:00", "09:00 - 09:30", "09:30 - 10:00",
        "10:00 - 10:30", "10:30 - 11:00", "11:00 - 11:30",
        "14:00 - 14:30", "14:30 - 15:00", "15:00 - 15:30"
    );

    private final AppointmentRepository appointments;
    private final AppointmentModificationRepository modifications;
    private final HospitalRepository hospitals;
    private final HospitalBlockedSlotRepository blockedSlots;
    private final UserRepository users;
    private final NotificationService notificationService;

    public AppointmentService(AppointmentRepository appointments, AppointmentModificationRepository modifications,
            HospitalRepository hospitals, HospitalBlockedSlotRepository blockedSlots, UserRepository users, NotificationService notificationService) {
        this.appointments = appointments;
        this.modifications = modifications;
        this.hospitals = hospitals;
        this.blockedSlots = blockedSlots;
        this.users = users;
        this.notificationService = notificationService;
    }

    @Transactional(readOnly = true)
    public List<HospitalResponse> getHospitals() {
        return hospitals.findAll().stream().map(HospitalResponse::of).toList();
    }

    @Transactional(readOnly = true)
    public List<TimeSlotResponse> getAvailableSlots(Long hospitalId, String department, LocalDate date) {
        var hospitalOpt = hospitals.findById(hospitalId);
        Hospital hospital = hospitalOpt.orElse(null);

        List<Appointment> bookedAppts = (department != null && !department.isBlank())
            ? appointments.findByHospitalIdAndDepartmentAndAppointmentDateAndStatusNotIn(hospitalId, department.trim(), date, TERMINAL_STATUSES)
            : appointments.findByHospitalIdAndAppointmentDateAndStatusNotIn(hospitalId, date, TERMINAL_STATUSES);

        var bookedSlots = bookedAppts.stream()
            .map(Appointment::getTimeSlot)
            .collect(java.util.stream.Collectors.toSet());

        var pendingMods = modifications.findByHospitalIdAndStatus(hospitalId, ModificationStatus.PENDING, PageRequest.of(0, 100));
        pendingMods.getContent().stream()
            .filter(m -> m.getNewDate().equals(date))
            .filter(m -> department == null || department.isBlank() || m.getAppointment().getDepartment().equalsIgnoreCase(department.trim()))
            .forEach(m -> bookedSlots.add(m.getNewTimeSlot()));

        var blockedList = blockedSlots.findByHospitalIdAndBlockedDate(hospitalId, date);
        List<String> generatedSlots = generateSlotsForHospital(hospital);

        for (HospitalBlockedSlot b : blockedList) {
            if (b.getDepartment() == null || department == null || b.getDepartment().equalsIgnoreCase(department)) {
                if (b.getTimeSlot() == null) {
                    bookedSlots.addAll(generatedSlots);
                } else {
                    bookedSlots.add(b.getTimeSlot());
                }
            }
        }

        boolean isToday = date.equals(LocalDate.now());
        LocalTime nowTime = LocalTime.now(ZoneOffset.UTC);

        return generatedSlots.stream()
            .map(slot -> {
                boolean isBooked = bookedSlots.contains(slot);
                boolean isPast = isToday && parseSlotStartTime(slot).isBefore(nowTime);
                boolean isAvailable = !isBooked && !isPast;
                return new TimeSlotResponse(slot, isAvailable);
            })
            .toList();
    }

    private List<String> generateSlotsForHospital(Hospital hospital) {
        if (hospital == null) return ALL_SLOTS;
        try {
            LocalTime start = LocalTime.parse(hospital.getWorkingHoursStart());
            LocalTime end = LocalTime.parse(hospital.getWorkingHoursEnd());
            int duration = hospital.getSlotDurationMinutes() > 0 ? hospital.getSlotDurationMinutes() : 30;

            List<String> list = new ArrayList<>();
            LocalTime current = start;
            while (current.plusMinutes(duration).isBefore(end) || current.plusMinutes(duration).equals(end)) {
                LocalTime next = current.plusMinutes(duration);
                list.add(String.format("%02d:%02d - %02d:%02d", current.getHour(), current.getMinute(), next.getHour(), next.getMinute()));
                current = next;
            }
            if (!list.isEmpty()) return list;
        } catch (Exception e) {
        }
        return ALL_SLOTS;
    }

    private static LocalTime parseSlotStartTime(String slot) {
        try {
            if (slot != null && slot.contains("-")) {
                return LocalTime.parse(slot.split("-")[0].trim());
            }
        } catch (Exception e) {
        }
        return LocalTime.of(0, 0);
    }

    @Transactional
    public AppointmentResponse create(long patientId, CreateAppointmentRequest body) {
        var patient = users.findById(patientId)
            .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "UNAUTHENTICATED", "Compte patient introuvable."));

        boolean taken = appointments.existsByHospitalIdAndDepartmentAndAppointmentDateAndTimeSlotAndStatusNotIn(
            body.hospitalId(), body.department(), body.appointmentDate(), body.timeSlot(), TERMINAL_STATUSES
        );
        if (taken) {
            throw ApiException.conflict("APPOINTMENT_SLOT_TAKEN", "Désolé, ce créneau horaire n'est plus disponible. Veuillez en sélectionner un autre.");
        }

        var appt = new Appointment(
            patient, body.hospitalId(), body.hospitalName(), body.department(),
            body.appointmentDate(), body.timeSlot(), body.reason(), body.additionalInfo()
        );

        return AppointmentResponse.of(appointments.save(appt));
    }

    @Transactional(readOnly = true)
    public PageResponse<AppointmentResponse> list(long patientId, int page, int size) {
        var pageable = PageRequest.of(page, size, Sort.by(Sort.Order.desc("createdAt")));
        return PageResponse.of(appointments.findByPatientId(patientId, pageable), AppointmentResponse::of);
    }

    @Transactional(readOnly = true)
    public PageResponse<AppointmentResponse> searchPatientAppointments(
            long patientId,
            String search,
            Long hospitalId,
            String department,
            AppointmentStatus status,
            LocalDate date,
            LocalDate startDate,
            LocalDate endDate,
            int page,
            int size,
            String sortBy,
            String sortOrder) {

        var sortField = sortBy != null && !sortBy.isBlank() ? sortBy : "createdAt";
        var direction = "ASC".equalsIgnoreCase(sortOrder) ? Sort.Direction.ASC : Sort.Direction.DESC;
        var pageable = PageRequest.of(page, size, Sort.by(direction, sortField));

        var spec = AppointmentSpecification.patientSearch(
            patientId, search, hospitalId, department, status, date, startDate, endDate
        );

        return PageResponse.of(appointments.findAll(spec, pageable), AppointmentResponse::of);
    }

    @Transactional(readOnly = true)
    public PageResponse<AppointmentResponse> searchHospitalAppointments(
            Long hospitalId,
            String patientName,
            String search,
            String department,
            AppointmentStatus status,
            LocalDate date,
            LocalDate startDate,
            LocalDate endDate,
            String timeSlot,
            int page,
            int size,
            String sortBy,
            String sortOrder) {

        var sortField = sortBy != null && !sortBy.isBlank() ? sortBy : "createdAt";
        var direction = "ASC".equalsIgnoreCase(sortOrder) ? Sort.Direction.ASC : Sort.Direction.DESC;
        var pageable = PageRequest.of(page, size, Sort.by(direction, sortField));

        var spec = AppointmentSpecification.hospitalSearch(
            hospitalId, patientName, search, department, status, date, startDate, endDate, timeSlot
        );

        return PageResponse.of(appointments.findAll(spec, pageable), AppointmentResponse::of);
    }

    @Transactional(readOnly = true)
    public HospitalStatisticsResponse getHospitalStatistics(Long hospitalId, Integer year) {
        int selectedYear = year != null ? year : Year.now().getValue();
        var startOfYear = LocalDateTime.of(selectedYear, 1, 1, 0, 0, 0).toInstant(ZoneOffset.UTC);
        var endOfYear = LocalDateTime.of(selectedYear, 12, 31, 23, 59, 59).toInstant(ZoneOffset.UTC);

        List<Appointment> list = hospitalId != null
            ? appointments.findByHospitalIdAndCreatedAtBetween(hospitalId, startOfYear, endOfYear)
            : appointments.findByCreatedAtBetween(startOfYear, endOfYear);

        long total = list.size();
        long confirmed = list.stream().filter(a -> a.getStatus() == AppointmentStatus.CONFIRMED).count();
        long pending = list.stream().filter(a -> a.getStatus() == AppointmentStatus.PENDING).count();
        long cancelled = list.stream().filter(a -> a.getStatus() == AppointmentStatus.CANCELLED).count();
        long rejected = list.stream().filter(a -> a.getStatus() == AppointmentStatus.REJECTED).count();
        long completed = list.stream().filter(a -> a.getStatus() == AppointmentStatus.COMPLETED).count();

        Map<Integer, Long> monthCounts = new HashMap<>();
        for (int m = 1; m <= 12; m++) monthCounts.put(m, 0L);

        for (Appointment a : list) {
            int m = a.getCreatedAt().atZone(ZoneOffset.UTC).getMonthValue();
            monthCounts.put(m, monthCounts.getOrDefault(m, 0L) + 1);
        }

        List<MonthlyCount> breakdown = new ArrayList<>();
        int peakMonth = 1;
        long maxCount = -1;

        for (int m = 1; m <= 12; m++) {
            long c = monthCounts.get(m);
            breakdown.add(new MonthlyCount(m, c));
            if (c > maxCount) {
                maxCount = c;
                peakMonth = m;
            }
        }

        double average = total / 12.0;

        return new HospitalStatisticsResponse(
            total, confirmed, pending, cancelled, rejected, completed,
            selectedYear, peakMonth, Math.round(average * 100.0) / 100.0, breakdown
        );
    }

    @Transactional(readOnly = true)
    public AppointmentResponse getById(long patientId, long id) {
        return AppointmentResponse.of(owned(patientId, id));
    }

    @Transactional
    public AppointmentResponse update(long patientId, long id, CreateAppointmentRequest body) {
        var appt = owned(patientId, id);
        if (!appt.getStatus().isEditable()) {
            throw ApiException.conflict("INVALID_STATUS_TRANSITION", "Ce rendez-vous ne peut plus être modifié.");
        }

        appt.update(body.appointmentDate(), body.timeSlot(), body.reason(), body.additionalInfo());
        return AppointmentResponse.of(appointments.save(appt));
    }

    @Transactional
    public AppointmentResponse cancel(long patientId, long id) {
        var appt = owned(patientId, id);
        if (!appt.getStatus().isCancellable()) {
            throw ApiException.conflict("INVALID_STATUS_TRANSITION", "Ce rendez-vous ne peut plus être annulé.");
        }

        appt.cancel();
        notificationService.cancelAppointmentReminders(appt.getId());
        return AppointmentResponse.of(appointments.save(appt));
    }

    // =========================================================================
    // DECISION HÔPITAL (ACCEPTER / REFUSER)
    // =========================================================================

    @Transactional
    public AppointmentResponse decideAppointment(long requestId, AppointmentStatus targetStatus, String message) {
        var appt = appointments.findById(requestId)
            .orElseThrow(() -> ApiException.notFound("APPOINTMENT_NOT_FOUND", "Rendez-vous introuvable."));

        appt.decide(targetStatus, message);

        if (targetStatus == AppointmentStatus.CONFIRMED) {
            String notifTitle = "Rendez-vous accepté !";
            String notifMsg = "Bonne nouvelle ! " + appt.getHospitalName() + " a accepté votre rendez-vous pour le " +
                              appt.getAppointmentDate() + " à " + appt.getTimeSlot() + ".";
            notificationService.sendNotification(appt.getPatient(), appt, notifTitle, notifMsg, NotificationType.ACCEPTED);
            notificationService.scheduleAppointmentReminders(appt);
        } else if (targetStatus == AppointmentStatus.REJECTED) {
            String notifTitle = "Rendez-vous refusé";
            String notifMsg = "Votre demande de rendez-vous à " + appt.getHospitalName() + " pour le " + appt.getAppointmentDate() +
                              " a été refusée. " + (message != null ? "Motif : " + message : "Consultez l'application pour plus de détails.");
            notificationService.sendNotification(appt.getPatient(), appt, notifTitle, notifMsg, NotificationType.REJECTED);
            notificationService.cancelAppointmentReminders(appt.getId());
        }

        return AppointmentResponse.of(appointments.save(appt));
    }

    // =========================================================================
    // VÉRIFICATION DE PASS QR CODE ET ENREGISTREMENT D'ARRIVÉE (CHECK-IN)
    // =========================================================================

    @Transactional(readOnly = true)
    public VerifyQrResponse verifyQrCode(String token, Long staffHospitalId) {
        if (token == null || token.isBlank()) {
            throw ApiException.notFound("INVALID_QR_TOKEN", "Ce QR Code n'est pas valide.");
        }

        var cleanedToken = token.trim();
        var appt = appointments.findByQrToken(cleanedToken)
            .orElseThrow(() -> ApiException.notFound("INVALID_QR_TOKEN", "Ce QR Code n'est pas valide ou n'existe pas."));

        if (appt.getStatus() == AppointmentStatus.REJECTED) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "APPOINTMENT_REJECTED", "Ce rendez-vous a été refusé.");
        }
        if (appt.getStatus() == AppointmentStatus.CANCELLED) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "APPOINTMENT_CANCELLED", "Ce rendez-vous a été annulé.");
        }
        if (appt.getStatus() == AppointmentStatus.PENDING) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "APPOINTMENT_PENDING", "Ce rendez-vous n'a pas encore été confirmé par l'hôpital.");
        }

        if (staffHospitalId != null && !staffHospitalId.equals(appt.getHospitalId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "WRONG_HOSPITAL", "Ce rendez-vous n'appartient pas à votre établissement.");
        }

        return VerifyQrResponse.of(appt);
    }

    @Transactional
    public VerifyQrResponse checkInAppointment(Long appointmentId, Long staffUserId, Long staffHospitalId) {
        var appt = appointments.findById(appointmentId)
            .orElseThrow(() -> ApiException.notFound("APPOINTMENT_NOT_FOUND", "Rendez-vous introuvable."));

        if (staffHospitalId != null && !staffHospitalId.equals(appt.getHospitalId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "WRONG_HOSPITAL", "Ce rendez-vous n'appartient pas à votre établissement.");
        }

        if (appt.getStatus() != AppointmentStatus.CONFIRMED) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS", "Seuls les rendez-vous confirmés peuvent faire l'objet d'un check-in.");
        }

        if (appt.isCheckedIn()) {
            throw ApiException.conflict("ALREADY_CHECKED_IN", "Ce rendez-vous a déjà fait l'objet d'un enregistrement d'arrivée.");
        }

        var staffUser = users.findById(staffUserId).orElse(null);
        appt.checkIn(staffUser);

        return VerifyQrResponse.of(appointments.save(appt));
    }

    // =========================================================================
    // GESTION PLANNING & BLOCAGE CRÉNEAUX HÔPITAL
    // =========================================================================

    @Transactional
    public HospitalResponse updateHospitalSchedule(Long hospitalId, HospitalScheduleRequest body) {
        var hospital = hospitals.findById(hospitalId)
            .orElseThrow(() -> ApiException.notFound("HOSPITAL_NOT_FOUND", "Hôpital introuvable."));
        hospital.updateSchedule(body.workingHoursStart(), body.workingHoursEnd(),
            body.slotDurationMinutes() != null ? body.slotDurationMinutes() : 30, body.availableDays());
        return HospitalResponse.of(hospitals.save(hospital));
    }

    @Transactional
    public BlockedSlotResponse blockSlot(BlockSlotRequest body) {
        var blocked = new HospitalBlockedSlot(body.hospitalId(), body.department(), body.blockedDate(), body.timeSlot(), body.reason());
        return new BlockedSlotResponse(
            blockedSlots.save(blocked).getId(),
            blocked.getHospitalId(),
            blocked.getDepartment(),
            blocked.getBlockedDate(),
            blocked.getTimeSlot(),
            blocked.getReason(),
            blocked.getCreatedAt()
        );
    }

    @Transactional(readOnly = true)
    public List<BlockedSlotResponse> getBlockedSlots(Long hospitalId) {
        return blockedSlots.findByHospitalId(hospitalId).stream()
            .map(b -> new BlockedSlotResponse(b.getId(), b.getHospitalId(), b.getDepartment(), b.getBlockedDate(), b.getTimeSlot(), b.getReason(), b.getCreatedAt()))
            .toList();
    }

    @Transactional
    public void unblockSlot(Long blockedSlotId) {
        blockedSlots.deleteById(blockedSlotId);
    }

    // =========================================================================
    // MODIFICATION REQUEST WORKFLOW (MODULE E4)
    // =========================================================================

    @Transactional
    public ModificationResponse createModificationRequest(long patientId, long appointmentId, CreateModificationRequest body) {
        var appt = owned(patientId, appointmentId);

        if (!appt.getStatus().isCancellable()) {
            throw ApiException.conflict("INVALID_STATUS_TRANSITION", "Ce rendez-vous ne peut pas faire l'objet d'une demande de modification.");
        }

        boolean hasPending = modifications.existsByAppointmentIdAndStatus(appointmentId, ModificationStatus.PENDING);
        if (hasPending) {
            throw ApiException.conflict("MODIFICATION_ALREADY_PENDING", "Une demande de modification est déjà en attente d'approbation pour ce rendez-vous.");
        }

        boolean taken = appointments.existsByHospitalIdAndDepartmentAndAppointmentDateAndTimeSlotAndStatusNotIn(
            appt.getHospitalId(), appt.getDepartment(), body.newDate(), body.newTimeSlot(), TERMINAL_STATUSES
        );
        if (taken) {
            throw ApiException.conflict("APPOINTMENT_SLOT_TAKEN", "Désolé, ce créneau horaire n'est plus disponible. Veuillez en sélectionner un autre.");
        }

        var mod = new AppointmentModificationRequest(
            appt, appt.getPatient(), appt.getHospitalId(), appt.getHospitalName(),
            appt.getAppointmentDate(), appt.getTimeSlot(), appt.getReason(),
            body.newDate(), body.newTimeSlot(), body.newReason(), body.patientMessage()
        );

        return ModificationResponse.of(modifications.save(mod));
    }

    @Transactional(readOnly = true)
    public PageResponse<ModificationResponse> listPatientModifications(long patientId, int page, int size) {
        var pageable = PageRequest.of(page, size, Sort.by(Sort.Order.desc("createdAt")));
        return PageResponse.of(modifications.findByPatientId(patientId, pageable), ModificationResponse::of);
    }

    @Transactional(readOnly = true)
    public PageResponse<ModificationResponse> listHospitalPendingModifications(Long hospitalId, int page, int size) {
        var pageable = PageRequest.of(page, size, Sort.by(Sort.Order.asc("createdAt")));
        if (hospitalId != null) {
            return PageResponse.of(modifications.findByHospitalIdAndStatus(hospitalId, ModificationStatus.PENDING, pageable), ModificationResponse::of);
        }
        return PageResponse.of(modifications.findByStatus(ModificationStatus.PENDING, pageable), ModificationResponse::of);
    }

    @Transactional
    public ModificationResponse reviewModificationRequest(long requestId, ReviewModificationRequest body) {
        var mod = modifications.findById(requestId)
            .orElseThrow(() -> ApiException.notFound("MODIFICATION_NOT_FOUND", "Demande de modification introuvable."));

        if (mod.getStatus() != ModificationStatus.PENDING) {
            throw ApiException.conflict("INVALID_STATUS_TRANSITION", "Cette demande de modification a déjà été traitée.");
        }

        var appt = mod.getAppointment();

        if (Boolean.TRUE.equals(body.approved())) {
            boolean taken = appointments.existsByHospitalIdAndDepartmentAndAppointmentDateAndTimeSlotAndStatusNotIn(
                mod.getHospitalId(), appt.getDepartment(), mod.getNewDate(), mod.getNewTimeSlot(), TERMINAL_STATUSES
            );
            if (taken && !(appt.getAppointmentDate().equals(mod.getNewDate()) && appt.getTimeSlot().equals(mod.getNewTimeSlot()))) {
                throw ApiException.conflict("APPOINTMENT_SLOT_TAKEN", "Désolé, ce créneau horaire n'est plus disponible. Veuillez en sélectionner un autre.");
            }

            appt.update(mod.getNewDate(), mod.getNewTimeSlot(), mod.getNewReason(), appt.getAdditionalInfo());
            appointments.save(appt);

            mod.approve(body.hospitalResponse());

            String notifTitle = "Demande de modification approuvée !";
            String notifMsg = "L'établissement " + appt.getHospitalName() + " a approuvé votre demande de modification. Votre rendez-vous est maintenant fixé au " +
                              appt.getAppointmentDate() + " à " + appt.getTimeSlot() + ".";
            notificationService.sendNotification(appt.getPatient(), appt, notifTitle, notifMsg, NotificationType.MODIFICATION_APPROVED);
            notificationService.scheduleAppointmentReminders(appt);

        } else {
            mod.reject(body.hospitalResponse());

            String notifTitle = "Demande de modification refusée";
            String notifMsg = "Votre demande de modification pour le rendez-vous à " + appt.getHospitalName() + " a été refusée. Votre rendez-vous d'origine reste maintenu au " +
                              appt.getAppointmentDate() + " à " + appt.getTimeSlot() + ". " + (body.hospitalResponse() != null ? "Motif : " + body.hospitalResponse() : "");
            notificationService.sendNotification(appt.getPatient(), appt, notifTitle, notifMsg, NotificationType.MODIFICATION_REJECTED);
        }

        return ModificationResponse.of(modifications.save(mod));
    }

    private Appointment owned(long patientId, long id) {
        return appointments.findByIdAndPatientId(id, patientId)
            .orElseThrow(() -> ApiException.notFound("APPOINTMENT_NOT_FOUND", "Rendez-vous introuvable."));
    }
}
