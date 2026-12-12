import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../flight_search/domain/flight.dart';
import '../data/booking_repository.dart';
import '../domain/booking_draft.dart';

final bookingProvider = NotifierProvider<BookingController, BookingDraft?>(
  BookingController.new,
);

class BookingController extends Notifier<BookingDraft?> {
  @override
  BookingDraft? build() => null;
  int _request = 0;
  Future<void> start(FlightSelection selection) async {
    final request = ++_request;
    final repo = ref.read(bookingRepositoryProvider);
    final flights = [selection.outbound, ?selection.inbound];
    final inventories = await Future.wait(flights.map(repo.inventory));
    if (!ref.mounted || request != _request) return;
    final old = state;
    final count = selection.criteria.passengers;
    final people = [...?old?.people];
    while (people.length < count) {
      people.add(const Traveller());
    }
    state = BookingDraft(
      id: old?.id ?? newDraftId(),
      selection: selection,
      people: List.unmodifiable(people),
      email: old?.email ?? '',
      phone: old?.phone ?? '',
      revision: (old?.revision ?? 0) + 1,
      legs: List.unmodifiable([
        for (var i = 0; i < flights.length; i++)
          BookingLeg.reconcile(
            flights[i],
            inventories[i],
            count,
            old?.legs
                .where(
                  (l) =>
                      l.flight.id == flights[i].id &&
                      l.flight.cabin == flights[i].cabin,
                )
                .firstOrNull,
          ),
      ]),
    );
  }

  void _leg(int index, BookingLeg leg) {
    final d = state!;
    final legs = [...d.legs];
    legs[index] = leg;
    state = d.copy(legs: legs);
  }

  void fare(int leg, String id) {
    final l = state!.legs[leg];
    final f = l.inventory.fares.where((f) => f.id == id).firstOrNull;
    if (f != null && f.id != l.fare.id) _leg(leg, l.copy(fare: f));
  }

  void person(int index, Traveller p) {
    final d = state!;
    final people = [...d.people];
    people[index] = p;
    state = d.copy(people: people);
  }

  void changeName(int index, String name) =>
      person(index, Traveller(name: name, birth: state!.people[index].birth));
  void changeBirth(int index, DateTime birth) =>
      person(index, Traveller(name: state!.people[index].name, birth: birth));

  void contact({String? email, String? phone}) {
    state = state!.copy(email: email, phone: phone);
  }

  bool seat(int leg, int passenger, String number) {
    final d = state!;
    if (passenger < 1 || passenger > d.count) return false;
    final l = d.legs[leg], seats = {...d.legs[leg].seats};
    final candidate = l.inventory.seats
        .where((s) => s.number == number && s.available)
        .firstOrNull;
    if (candidate == null ||
        seats.entries.any(
          (e) => e.key != passenger && e.value.number == number,
        )) {
      return false;
    }
    if (seats[passenger]?.number == number) {
      seats.remove(passenger);
    } else {
      seats[passenger] = candidate;
    }
    _leg(leg, l.copy(seats: seats));
    return true;
  }

  void bag(int leg, int passenger, String? id) {
    if (passenger < 1 || passenger > state!.count) return;
    final l = state!.legs[leg], bags = {...state!.legs[leg].bags};
    if (id == null) {
      bags.remove(passenger);
    } else {
      final item = l.inventory.bags.where((b) => b.id == id).firstOrNull;
      if (item == null) return;
      bags[passenger] = item;
    }
    _leg(leg, l.copy(bags: bags));
  }

  bool move(BookingStep target) {
    final d = state;
    if (d == null ||
        target.index > d.step.index + 1 ||
        target == BookingStep.review ||
        (target.index > BookingStep.passengers.index && !d.detailsValid)) {
      return false;
    }
    state = d.copy(step: target);
    return true;
  }

  Future<bool> review() async {
    final d = state;
    if (d == null || d.step != BookingStep.baggage || !d.detailsValid) {
      return false;
    }
    final reviewed = d.copy(step: BookingStep.review);
    await ref.read(bookingRepositoryProvider).save(reviewed);
    if (!ref.mounted || !identical(state, d)) return false;
    state = reviewed;
    return true;
  }
}
