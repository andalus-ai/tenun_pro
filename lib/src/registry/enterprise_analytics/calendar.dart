import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../../charts/advanced_pie_radial/pie.dart' as pie;
import '../../charts/enterprise_analytics/core.dart' as enterprise;

const Set<ChartType> tenunProEnterpriseCalendarTypes = {
  ChartType.calendar,
  ChartType.calendarPie,
};

final tenunProCalendarRegistration = ChartRegistration(
  type: ChartType.calendar,
  typeString: 'calendar',
  fromJson: enterprise.CalendarChartConfig.fromJson,
  description: 'Calendar chart',
  tags: const ['calendar', 'enterprise', 'pro'],
);

final tenunProCalendarPieRegistration = ChartRegistration(
  type: ChartType.calendarPie,
  typeString: 'calendarpie',
  aliases: const ['piecal'],
  fromJson: pie.CalendarPieChartConfig.fromJson,
  description: 'Calendar mini-pie chart',
  tags: const ['calendar', 'pie', 'enterprise', 'pro'],
);

final tenunProEnterpriseCalendarChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProCalendarRegistration,
      tenunProCalendarPieRegistration,
    ]);

final tenunProEnterpriseCalendarChartsBundle = RegistrationBundle(
  name: 'tenun_pro_enterprise_calendar',
  description: 'Commercial calendar and calendar mini-pie registrations.',
  registrations: tenunProEnterpriseCalendarChartRegistrations,
);
