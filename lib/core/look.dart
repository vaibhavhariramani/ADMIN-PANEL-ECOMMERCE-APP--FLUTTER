import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../features/shell.dart';

/// How each section is drawn on the home grid and in the menu: its colour,
/// its illustration and a one-line description.
class SectionLook {
  const SectionLook(this.color, this.blurb, this.group);
  final Color color;
  final String blurb;
  final String group;

  static const sell = 'Sell';
  static const catalogue = 'Catalogue';
  static const team = 'Team';
  static const reach = 'Customers';
  static const store = 'Store';
  static const groups = [sell, catalogue, reach, team, store];
}

const _looks = <Section, SectionLook>{
  Section.home: SectionLook(Color(0xFF0077D1), 'Dashboard', SectionLook.store),
  Section.billing: SectionLook(Color(0xFF0077D1), 'Scan items and take payment', SectionLook.sell),
  Section.bills: SectionLook(Color(0xFF7C3AED), 'Staff bills to review', SectionLook.sell),
  Section.sales: SectionLook(Color(0xFF16A34A), 'Takings and profit by day', SectionLook.sell),
  Section.orders: SectionLook(Color(0xFFDB2777), 'Accept, pack and deliver', SectionLook.sell),
  Section.products: SectionLook(Color(0xFF10B981), 'Prices, stock and barcodes', SectionLook.catalogue),
  Section.categories: SectionLook(Color(0xFFF59E0B), 'Aisles shown in the shop app', SectionLook.catalogue),
  Section.offers: SectionLook(Color(0xFFE11D48), 'Discounts on chosen items', SectionLook.catalogue),
  Section.banners: SectionLook(Color(0xFF0EA5A4), 'Home screen slides', SectionLook.catalogue),
  Section.customers: SectionLook(Color(0xFF9333EA), 'Order history and loyalty', SectionLook.reach),
  Section.notifications: SectionLook(Color(0xFFEA580C), 'Push messages to shoppers', SectionLook.reach),
  Section.roster: SectionLook(Color(0xFF4F46E5), 'Who works when', SectionLook.team),
  Section.attendance: SectionLook(Color(0xFF0284C7), 'Shifts and approvals', SectionLook.team),
  Section.salary: SectionLook(Color(0xFFF97316), 'Monthly pay from the roster', SectionLook.team),
  Section.staff: SectionLook(Color(0xFF0891B2), 'Roles and join requests', SectionLook.team),
  Section.settings: SectionLook(Color(0xFF475569), 'Store details and appearance', SectionLook.store),
};

extension SectionLooks on Section {
  SectionLook get look => _looks[this]!;
  Color get color => look.color;
  String get art => 'assets/illustrations/$name.svg';
}

/// The section's illustration.
class SectionArt extends StatelessWidget {
  const SectionArt(this.section, {super.key, this.size = 64});
  final Section section;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        section.art,
        width: size,
        height: size,
        excludeFromSemantics: true,
      );
}

/// A soft wash of [color] for chips and icon backgrounds, readable in both
/// themes.
Color tint(BuildContext context, Color color, [double light = .12, double dark = .22]) =>
    color.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? dark : light);
