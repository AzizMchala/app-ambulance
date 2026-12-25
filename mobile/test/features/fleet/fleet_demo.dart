// Point d'entrée de démonstration hors ligne. Aucune donnée envoyée à l'API.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/app/app.dart';
import 'package:urgences_medicales/app/router/app_router.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_screen.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';

class DemoSession extends SessionController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: '1',
    fullName: 'Démo hors ligne',
    email: 'demo@example.test',
    role: 'RESPONDER',
  );
  @override
  Future<void> logout() async {
    state = const AsyncData(null);
  }
}

void main() {
  final fake = MemoryFleet();
  runApp(
    ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(DemoSession.new),
        fleetRepository.overrideWithValue(fake),
        appRouterProvider.overrideWith((ref) {
          final loggedIn = ref.watch(sessionControllerProvider).value != null;
          final router = GoRouter(
            initialLocation: loggedIn ? '/fleet/list' : '/end',
            routes: [
              ...fleetRoutes,
              GoRoute(
                path: '/end',
                builder: (_, s) => const Scaffold(
                  body: Center(child: Text('Simulation terminée')),
                ),
              ),
              GoRoute(path: '/hospital', redirect: (_, s) => '/fleet/missions'),
              GoRoute(
                path: '/hospital/:id',
                builder: (c, s) => Scaffold(
                  appBar: AppBar(title: const Text('SOS simulé')),
                  body: const Center(
                    child: Text('Tunis • Demande de démonstration'),
                  ),
                ),
              ),
            ],
          );
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const Banner(
        message: 'DÉMO',
        location: BannerLocation.topEnd,
        textDirection: TextDirection.ltr,
        child: UrgencesApp(),
      ),
    ),
  );
}

class MemoryFleet implements FleetRepository {
  int sequence = 10;
  final Item state = {
    'admin': true,
    'dispatcher': true,
    'vehicles': <Item>[
      {
        'id': 1,
        'version': 0,
        'plate_number': 'DEMO-1',
        'governorate': 'Tunis',
        'vehicle_type': 'BASIC',
        'body_style': 'VAN',
        'label': 'Unité Tunis',
        'status': 'AVAILABLE',
        'paramedic_user_id': 2,
      },
    ],
    'teams': <Item>[],
    'profiles': <Item>[
      {
        'id': 1,
        'version': 0,
        'full_name': 'Agent démo',
        'professional_id': 'T1',
        'user_id': 2,
        'approved': 1,
      },
    ],
    'accounts': <Item>[
      {'id': 3, 'full_name': 'Agent auxiliaire'},
    ],
    'logbook': <Item>[],
    'equipment': <Item>[],
    'slots': <Item>[],
    'missions': <Item>[],
    'requests': <Item>[
      {'id': 1, 'address': 'Tunis'},
    ],
  };
  @override
  Future<Item> read() async => state;
  String text(Item b, String k) {
    final s = b[k]?.toString().trim() ?? '';
    if (s.isEmpty) throw StateError('Champ obligatoire');
    return s;
  }

  @override
  Future<int> send(String action, Item b) async {
    final vehicles = state.rows('vehicles'),
        profiles = state.rows('profiles'),
        requests = state.rows('requests');
    final table = switch (action) {
      'slot' || 'deleteSlot' => 'slots',
      'equipment' || 'deleteEquipment' => 'equipment',
      'createDriver' ||
      'profile' ||
      'archiveProfile' ||
      'deleteProfile' ||
      'approve' => 'profiles',
      'team' || 'deleteTeam' => 'teams',
      'advance' => 'missions',
      _ => 'vehicles',
    };
    final rows = state.rows(table);
    final create = b['id'] == null;
    final row = create
        ? <String, dynamic>{'id': sequence++, 'version': -1}
        : rows.singleWhere((r) => r['id'] == b['id']);
    final id = row['id'] as int;
    final busy = row['status'] == 'ASSIGNED';
    void check(bool ok) {
      if (!ok) throw StateError('Conflit de saisie ou de disponibilité');
    }

    void bump(Item r) {
      r['version'] = (r['version'] as int) + 1;
    }

    check(create || row['version'] == b['version']);
    if (b['teamId'] != null) {
      check(
        state.rows('teams').any((t) => t['id'] == b['teamId']) &&
            !vehicles.any((v) => v != row && v['team_id'] == b['teamId']),
      );
    }
    switch (action) {
      case 'logbook':
        final logs = state.rows('logbook');
        if (b['undoId'] != null) {
          logs.removeWhere(
            (e) => e['ambulance_id'] == id && e['id'] == b['undoId'],
          );
        } else {
          logs.insert(0, {
            'id': sequence++,
            'ambulance_id': id,
            'kind': b['kind'],
            'odometer': b['odometer'],
            'fuel_level': b['fuelLevel'],
            'litres': b['litres'],
            'amount': b['amount'],
            'due_date': b['dueDate'],
            'due_km': b['dueKm'],
            'reference_no': b['referenceNo'],
            'recorded_at': DateTime.now().toUtc().toIso8601String(),
          });
        }
      case 'team':
        check(
          !vehicles.any((v) => v['team_id'] == id && v['status'] == 'ASSIGNED'),
        );
        row.addAll({'name': text(b, 'name'), 'members': b['members']});
      case 'deleteTeam':
        final linked = vehicles.where((v) => v['team_id'] == id).firstOrNull;
        check(
          linked?['id'] == b['ambulanceId'] && linked?['status'] != 'ASSIGNED',
        );
        if (linked != null) {
          linked['team_id'] = null;
          bump(linked);
        }
        rows.remove(row);
      case 'vehicle':
        if (create && b['userId'] != null) {
          check(
            profiles.any(
                  (p) => p['user_id'] == b['userId'] && p['approved'] == 1,
                ) &&
                !vehicles.any((v) => v['paramedic_user_id'] == b['userId']),
          );
        }
        final plate = text(b, 'registration').toUpperCase();
        check(!vehicles.any((v) => v != row && v['plate_number'] == plate));
        row.addAll({
          'plate_number': plate,
          if (b.containsKey('governorate')) 'governorate': b['governorate'],
          'label': text(b, 'label'),
          'vehicle_type': text(b, 'vehicleType'),
          'body_style': b['bodyStyle'] ?? row['body_style'] ?? 'VAN',
          if (create) ...{
            'status': 'AVAILABLE',
            'team_id': b['teamId'],
            'paramedic_user_id': b['userId'],
          },
        });
      case 'availability':
        check(
          !busy &&
              [
                'AVAILABLE',
                'OUT_OF_SERVICE',
                'MAINTENANCE',
              ].contains(b['status']),
        );
        row['maintenance_reason'] = b['status'] == 'MAINTENANCE'
            ? text(b, 'reason')
            : null;
        row['status'] = b['status'];
      case 'createAndAssign':
        check(
          !busy && row['paramedic_user_id'] == null && b['approved'] == true,
        );
        final code = text(b, 'professionalId');
        check(!profiles.any((p) => p['professional_id'] == code));
        final uid = sequence++;
        profiles.add({
          'id': sequence++,
          'version': 0,
          'user_id': uid,
          'local_driver': 1,
          'full_name': text(b, 'name'),
          'approved': 1,
          'professional_id': code,
          'qualification': b['qualification'],
        });
        if (b.containsKey('teamId')) row['team_id'] = b['teamId'];
        row['paramedic_user_id'] = uid;
      case 'assign':
        final uid = b['userId'];
        check(
          !busy &&
              (uid == null ||
                  profiles.any(
                        (p) => p['approved'] == 1 && p['user_id'] == uid,
                      ) &&
                      !vehicles.any(
                        (v) => v != row && v['paramedic_user_id'] == uid,
                      )),
        );
        if (b.containsKey('teamId')) row['team_id'] = b['teamId'];
        row['paramedic_user_id'] = uid;
      case 'createDriver' || 'profile':
        final code = text(b, 'professionalId');
        check(!profiles.any((p) => p != row && p['professional_id'] == code));
        if (action == 'createDriver') {
          check(create && b['approved'] == true);
          row.addAll({'user_id': sequence++, 'approved': 1, 'local_driver': 1});
        } else if (create) {
          final accounts = state.rows('accounts');
          final account = accounts.singleWhere((x) => x['id'] == b['userId']);
          row.addAll({
            'user_id': account['id'],
            'full_name': account['full_name'],
            'approved': 0,
          });
          accounts.remove(account);
        }
        row.addAll({
          if (b['name'] != null) 'full_name': text(b, 'name'),
          'professional_id': code,
          'qualification': b['qualification'],
        });
      case 'approve' || 'archiveProfile' || 'deleteProfile':
        final approved = b['approved'] == true;
        if (!approved) {
          for (final v in vehicles.where(
            (v) => v['paramedic_user_id'] == row['user_id'],
          )) {
            check(v['status'] != 'ASSIGNED');
            v['paramedic_user_id'] = null;
            bump(v);
          }
        }
        row.addAll({
          'approved': approved ? 1 : 0,
          'rejection_reason': b['reason'],
        });
        if (action == 'deleteProfile') {
          state.rows('accounts').add({
            'id': row['user_id'],
            'full_name': row['full_name'],
          });
        }
        if (action == 'archiveProfile' || action == 'deleteProfile') {
          rows.remove(row);
        }
      case 'equipment':
        final qty = b['quantity'] as int;
        check(
          qty > 0 &&
              qty <= 999 &&
              (b['checkedAt'] == null ||
                  !DateTime.parse(
                    b['checkedAt'] as String,
                  ).isAfter(DateTime.now())),
        );
        row.addAll({
          'name': text(b, 'name'),
          'quantity': qty,
          'ambulance_id': b['ambulanceId'],
          'operational': b['operational'] == true ? 1 : 0,
          'checked_at': b['checkedAt'],
        });
      case 'slot':
        final start = DateTime.parse(text(b, 'startAt')),
            end = DateTime.parse(text(b, 'endAt'));
        check(
          start.isBefore(end) &&
              !rows.any(
                (s) =>
                    s != row &&
                    s['ambulance_id'] == b['ambulanceId'] &&
                    start.isBefore(DateTime.parse(s['end_at'] as String)) &&
                    end.isAfter(DateTime.parse(s['start_at'] as String)),
              ),
        );
        row.addAll({
          'start_at': b['startAt'],
          'end_at': b['endAt'],
          'note': b['note'],
          'ambulance_id': b['ambulanceId'],
        });
      case 'deleteEquipment' || 'deleteSlot' || 'archive':
        check(!busy);
        rows.remove(row);
      case 'reserve':
        check(row['status'] == 'AVAILABLE' && row['paramedic_user_id'] != null);
        final request = requests.singleWhere((r) => r['id'] == b['sosId']);
        requests.remove(request);
        row['status'] = 'ASSIGNED';
        bump(row);
        final mid = sequence++;
        state.rows('missions').add({
          'id': mid,
          'version': 0,
          'status': 'ASSIGNED',
          'ambulance_id': id,
          'sos_request_id': request['id'],
          'address': request['address'],
          'active_flag': 1,
          'assigned_at': DateTime.now().toUtc().toIso8601String(),
        });
        return mid;
      case 'advance':
        const steps = [
          'ASSIGNED',
          'EN_ROUTE',
          'ON_SITE',
          'TRANSPORTING',
          'ARRIVED',
          'COMPLETED',
        ];
        final next = text(b, 'status');
        check(
          row['active_flag'] == 1 &&
              (next == 'CANCELLED' ||
                  steps.indexOf(next) ==
                      steps.indexOf(row['status'] as String) + 1),
        );
        if (next == 'CANCELLED' || next == 'COMPLETED') {
          final v = vehicles.singleWhere((v) => v['id'] == row['ambulance_id']);
          v['status'] = 'AVAILABLE';
          bump(v);
          row['active_flag'] = null;
          if (next == 'CANCELLED') {
            requests.add({
              'id': row['sos_request_id'],
              'address': row['address'],
            });
          }
        }
        row['status'] = next;
      default:
        throw UnsupportedError(action);
    }
    bump(row);
    if (create) rows.add(row);
    return id;
  }
}
