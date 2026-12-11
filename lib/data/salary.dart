import '../core/format.dart';

/// What one month of someone's records adds up to.
typedef Pay = ({
  double amount,
  double hours,
  int rostered,
  int worked,
  int paidSick,
  int unpaid,
  int awaiting,
});

bool paidByTheHour(String role) => role == 'part_time' || role == 'seasonal';

/// Days are `yyyy-MM-dd`.
///
/// Hourly staff get approved hours plus paid sick days at [hoursPerDay].
/// Monthly staff get [rate] less one day's share for every rostered day before
/// [today] with no shift and no paid sick leave; a day is the salary divided by
/// the days rostered that month.
Pay computePay({
  required String role,
  required double rate,
  required int paidSickAllowance,
  required double hoursPerDay,
  required Set<String> rostered,
  required List<({String day, double hours, bool approved})> shifts,
  required Set<String> sickDays,
  required String today,
}) {
  final approved = shifts.where((s) => s.approved);
  final worked = {for (final s in approved) s.day};
  final waiting = {for (final s in shifts.where((s) => !s.approved)) s.day};
  final hours = approved.fold<double>(0, (a, s) => a + s.hours);
  final sick = (sickDays.intersection(rostered).difference(worked).toList()..sort());
  final paidSick = sick.take(paidSickAllowance).toSet();
  final unpaid = rostered
      .where((d) =>
          d.compareTo(today) < 0 &&
          !worked.contains(d) &&
          !waiting.contains(d) &&
          !paidSick.contains(d))
      .length;
  final amount = paidByTheHour(role)
      ? rate * (hours + paidSick.length * hoursPerDay)
      : rostered.isEmpty
          ? rate
          : rate - rate / rostered.length * unpaid;
  return (
    amount: round2(amount),
    hours: round2(hours),
    rostered: rostered.length,
    worked: worked.length,
    paidSick: paidSick.length,
    unpaid: unpaid,
    awaiting: waiting.difference(worked).length,
  );
}
