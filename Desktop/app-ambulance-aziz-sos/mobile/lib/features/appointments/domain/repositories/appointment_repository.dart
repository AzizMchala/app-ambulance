import '../../../../shared/models/page_result.dart';
import '../entities/appointment.dart';
import '../entities/appointment_draft.dart';
import '../entities/appointment_filter_query.dart';
import '../entities/appointment_modification_request.dart';
import '../entities/appointment_status.dart';
import '../entities/appointment_time_slot.dart';
import '../entities/hospital.dart';
import '../entities/hospital_statistics.dart';
import '../entities/verify_qr_result.dart';

abstract class AppointmentRepository {
  /// Récupère la liste des rendez-vous du patient avec recherche et filtres avancés.
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  });

  /// Recherche et filtrage avancé des rendez-vous côté hôpital/régulation.
  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  });

  /// Récupère le détail d'un rendez-vous par son identifiant.
  Future<Appointment> getById(int id);

  /// Crée un nouveau rendez-vous.
  Future<Appointment> create(AppointmentDraft draft);

  /// Met à jour un rendez-vous existant.
  Future<Appointment> update(int id, AppointmentDraft draft);

  /// Annule un rendez-vous.
  Future<Appointment> cancel(int id);

  /// Accepte ou refuse un rendez-vous côté hôpital.
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  });

  /// Récupère la liste des hôpitaux disponibles pour la prise de rendez-vous.
  Future<List<Hospital>> getHospitals();

  /// Récupère les créneaux horaires disponibles pour un hôpital, un service et une date donnée.
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  });

  // =========================================================================
  // VÉRIFICATION DE PASS QR CODE ET ENREGISTREMENT D'ARRIVÉE (CHECK-IN)
  // =========================================================================

  /// Vérifie la validité d'un Pass QR scanné à l'accueil.
  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  });

  /// Enregistre l'arrivée du patient à l'accueil.
  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  });

  // =========================================================================
  // STATISTIQUES & TABLEAU DE BORD (ESPACE HÔPITAL)
  // =========================================================================

  /// Récupère les statistiques annuelles des rendez-vous pour l'hôpital.
  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  });

  // =========================================================================
  // GESTION DU PLANNING ET BLOCAGE DE CRÉNEAUX HÔPITAL
  // =========================================================================

  /// Configure la plage horaire et la durée des créneaux de l'hôpital.
  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  });

  /// Bloque une date ou un créneau horaire spécifique.
  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  });

  /// Débloque un créneau ou une date.
  Future<void> unblockSlot(int id);

  // =========================================================================
  // DEMANDES DE MODIFICATION (WORKFLOW DE VALIDATION HÔPITAL)
  // =========================================================================

  /// Crée une demande de modification d'un rendez-vous (soumise à approbation).
  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required AppointmentDraft draft,
    String? patientMessage,
  });

  /// Récupère la liste des demandes de modification du patient.
  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  });

  /// Récupère les demandes de modification en attente côté hôpital.
  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  });

  /// Traite (Approuve ou Refuse) une demande de modification côté hôpital.
  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  });
}
